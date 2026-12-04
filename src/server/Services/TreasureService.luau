--!strict
-- OWNER: chase thread.
-- Gifts (one per player per TreasureRain, uses Rarity + pity) and shared treasures (first touch wins, server distance check). Banners.
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.
--
-- How a Gift works:
--   TreasureRain starts -> every loaded player gets a Gift box at their feet (GiftReady).
--   The roll happens right then, on the server, from the area they stand in (+ Mega, + their pity).
--   Touching the box or firing RequestOpenGift opens it (GiftOpened). Unopened Gifts open by
--   themselves when the next Collect starts, so nobody ever loses one by not noticing it.
-- How a shared treasure works:
--   3 (6 in a Mega Shake) spawn on random TreasureSpawn regions in areas someone here has unlocked.
--   The tier is rolled at spawn so clients can show beams and banners. The first player to touch it,
--   within Config.Treasure.ClaimDistance (server-checked) and with that area unlocked, gets it.
-- All of this is free luck. Robux never touches odds, Gifts or drops.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Ornaments = require(ReplicatedStorage.Shared.Ornaments)
local Rarity = require(ReplicatedStorage.Shared.Rarity)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

type Tier = Rarity.Tier
type Ornament = Ornaments.Ornament

type Roll = { tier: Tier, ornament: Ornament }

type PendingGift = {
	roll: Roll,
	model: Model?,
	opened: boolean,
}

type SharedTreasure = {
	id: string,
	roll: Roll,
	areaId: string,
	part: BasePart,
	claimed: boolean,
}

local TreasureService = {}

local rng = Random.new()
local function rand(): number
	return rng:NextNumber()
end

local pendingGifts: { [Player]: PendingGift } = {}
local treasures: { [string]: SharedTreasure } = {}

local treasureFolder: Folder
local giftFolder: Folder

local events: { [string]: RemoteEvent } = {}

local AREA_INDEX: { [string]: number } = {}
local AREA_BY_ID: { [string]: any } = {}
for i, area in Config.Areas do
	AREA_INDEX[area.Id] = i
	AREA_BY_ID[area.Id] = area
end

local function color(tier: Tier): Color3
	return Color3.fromRGB(tier.Color[1], tier.Color[2], tier.Color[3])
end

---------------------------------------------------------------------------
-- Areas
---------------------------------------------------------------------------

local function regionContains(part: BasePart, position: Vector3): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	-- Generous height so a player jumping or on a roof still counts as "in" the region.
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Z) <= half.Z
		and math.abs(localPos.Y) <= half.Y + 60
end

-- Which area a world position is in, from the AreaId of the TreasureSpawn / SnowflakeSpawn regions.
-- Falls back to the nearest region's area, then to the first area (the Village).
function TreasureService.AreaAt(position: Vector3): string
	local nearestArea, nearestDist = Config.Areas[1].Id, math.huge
	for _, tag in { Config.Tags.TreasureSpawn, Config.Tags.SnowflakeSpawn } do
		for _, inst in CollectionService:GetTagged(tag) do
			if not inst:IsA("BasePart") then
				continue
			end
			local areaId = inst:GetAttribute("AreaId")
			if type(areaId) ~= "string" or not AREA_BY_ID[areaId] then
				continue
			end
			if regionContains(inst, position) then
				return areaId
			end
			local d = (inst.Position - position).Magnitude
			if d < nearestDist then
				nearestArea, nearestDist = areaId, d
			end
		end
	end
	return nearestArea
end

local function rootPart(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The area a player is standing in, but never one they haven't unlocked (anti-exploit).
function TreasureService.PlayerArea(player: Player): string
	local root = rootPart(player)
	local data = DataService.Get(player)
	if not root or not data then
		return Config.Areas[1].Id
	end
	local areaId = TreasureService.AreaAt(root.Position)
	if data.Areas[areaId] then
		return areaId
	end
	return Config.Areas[1].Id
end

---------------------------------------------------------------------------
-- Golden Globe attributes (read by FxController to draw everyone's globe)
--   GoldenGlobe: bool, all 21 main ornaments owned
--   GoldenGlobeRings: number of Cosmic ornaments owned (0 to 3)
--   GoldenGlobeCrown: bool, owns the Secret (Globe-ception)
---------------------------------------------------------------------------

function TreasureService.RefreshGlobeAttributes(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local rings, crown = 0, false
	for _, o in Ornaments.List do
		if (data.Shelf[o.Id] or 0) > 0 then
			if o.Tier == "Cosmic" then
				rings += 1
			elseif o.Tier == "Secret" then
				crown = true
			end
		end
	end
	player:SetAttribute("GoldenGlobe", Ornaments.HasGoldenGlobe(data.Shelf))
	player:SetAttribute("GoldenGlobeRings", rings)
	player:SetAttribute("GoldenGlobeCrown", crown)
end

---------------------------------------------------------------------------
-- Rolling
---------------------------------------------------------------------------

local function pickOrnament(areaId: string, tier: Tier): Ornament
	local pool = Ornaments.Pool(areaId, tier.Id)
	if #pool == 0 then
		-- Should never happen (tests check every pool), but never hand out nothing.
		pool = Ornaments.Pool(Config.Areas[1].Id, "Frosty")
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function roll(areaId: string, isMega: boolean, isShared: boolean, pity: number?): Roll
	local area = AREA_BY_ID[areaId] or Config.Areas[1]
	local tier = Rarity.Roll(rand, {
		areaMultiplier = area.AuroraCosmicMultiplier,
		isMega = isMega,
		isSharedDrop = isShared,
		pity = pity,
	})
	return { tier = tier, ornament = pickOrnament(areaId, tier) }
end

-- Puts an ornament on the player's shelf. Returns isNew and duplicate coins given.
-- countsForPity: true for Gifts (they move the pity counter); any Diamond Ice+ resets it.
local function award(player: Player, r: Roll, countsForPity: boolean): (boolean, number, number)
	local data = DataService.Get(player)
	if not data then
		return false, 0, 0
	end
	local isNew = (data.Shelf[r.ornament.Id] or 0) == 0
	DataService.Update(player, "Shelf", function(shelf)
		shelf[r.ornament.Id] = (shelf[r.ornament.Id] or 0) + 1
		return shelf
	end)

	local coins = 0
	if not isNew then
		coins = Rarity.DuplicateCoins[r.tier.Id] or 0
		DataService.AddCoins(player, coins)
	end

	if countsForPity or r.tier.Rank >= 4 then
		DataService.Update(player, "Pity", function(old)
			return Rarity.NextPity(old or 0, r.tier)
		end)
	end

	if r.tier.Rank > (data.RarestFindRank or 0) then
		DataService.Update(player, "RarestFindRank", function()
			return r.tier.Rank
		end)
	end

	if not data.GoldenGlobe and Ornaments.HasGoldenGlobe(data.Shelf) then
		DataService.Update(player, "GoldenGlobe", function()
			return true
		end)
		events.Banner:FireAllClients(
			`{player.DisplayName} completed the shelf and earned the GOLDEN GLOBE!`,
			"Secret"
		)
	end

	TreasureService.RefreshGlobeAttributes(player)

	if r.tier.Banner then
		events.Banner:FireAllClients(
			`{player.DisplayName} found {r.ornament.Name}! ({r.tier.Name})`,
			r.tier.Id
		)
	end

	return isNew, coins, data.Pity
end

---------------------------------------------------------------------------
-- Models (simple placeholders; fx/map threads can dress them up by Tag/attributes)
---------------------------------------------------------------------------

local function newPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function buildGiftModel(owner: Player, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = `Gift_{owner.UserId}`
	local box = newPart({
		Name = "Box",
		Size = Vector3.new(2.4, 2.4, 2.4),
		Color = Config.Style.Colors.Candy,
		CFrame = cf,
		CanTouch = true,
	})
	box.Parent = model
	local gold = Config.Style.Colors.Gold
	newPart({ Name = "RibbonA", Size = Vector3.new(2.5, 2.5, 0.5), Color = gold, CFrame = cf }).Parent = model
	newPart({ Name = "RibbonB", Size = Vector3.new(0.5, 2.5, 2.5), Color = gold, CFrame = cf }).Parent = model
	local bowCf = cf * CFrame.new(0, 1.45, 0)
	newPart({
		Name = "BowL",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.8, 0.8, 0.8),
		Color = gold,
		CFrame = bowCf * CFrame.new(-0.35, 0, 0),
	}).Parent =
		model
	newPart({
		Name = "BowR",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.8, 0.8, 0.8),
		Color = gold,
		CFrame = bowCf * CFrame.new(0.35, 0, 0),
	}).Parent =
		model
	local light = Instance.new("PointLight")
	light.Color = gold
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = box
	model.PrimaryPart = box
	model:SetAttribute("OwnerUserId", owner.UserId)
	CollectionService:AddTag(model, "Gift")
	return model
end

local function buildTreasurePart(id: string, r: Roll, position: Vector3): BasePart
	local c = color(r.tier)
	local orb = newPart({
		Name = `Treasure_{id}`,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.6, 2.6, 2.6),
		Color = c,
		Material = Enum.Material.Glass,
		Reflectance = 0.15,
		CFrame = CFrame.new(position),
		CanTouch = true,
	})
	local cap = newPart({
		Name = "Cap",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 0.9, 0.9),
		Color = Config.Style.Colors.Gold,
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(position + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	cap.Parent = orb

	local light = Instance.new("PointLight")
	light.Color = c
	light.Range = 10 + r.tier.Rank * 2
	light.Brightness = 1 + r.tier.Rank * 0.4
	light.Parent = orb

	-- Glacier and up: a tall light beam so everyone sees where to run.
	if r.tier.Rank >= 3 then
		local a0 = Instance.new("Attachment")
		a0.Parent = orb
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 60, 0)
		a1.Parent = orb
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(c)
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.Width0 = 2.5
		beam.Width1 = 1.2
		beam.Transparency = NumberSequence.new(0.2, 1)
		beam.Parent = orb
	end

	orb:SetAttribute("TreasureId", id)
	orb:SetAttribute("TierId", r.tier.Id)
	orb:SetAttribute("OrnamentId", r.ornament.Id)
	CollectionService:AddTag(orb, "Treasure")
	return orb
end

---------------------------------------------------------------------------
-- Gifts
---------------------------------------------------------------------------

function TreasureService.OpenGift(player: Player)
	local gift = pendingGifts[player]
	if not gift or gift.opened then
		return
	end
	gift.opened = true
	pendingGifts[player] = nil
	if gift.model then
		gift.model:Destroy()
	end
	local isNew, coins, pity = award(player, gift.roll, true)
	events.GiftOpened:FireClient(player, gift.roll.ornament.Id, gift.roll.tier.Id, isNew, coins, pity)
end

-- A free Gift that opens at once (Advent Calendar). Same odds and pity as a normal Gift.
function TreasureService.GrantFreeGift(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local r = roll(TreasureService.PlayerArea(player), false, false, data.Pity)
	local isNew, coins, pity = award(player, r, true)
	events.GiftOpened:FireClient(player, r.ornament.Id, r.tier.Id, isNew, coins, pity)
	return true
end

local function giveGift(player: Player, isMega: boolean)
	local data = DataService.Get(player)
	if not data then
		return
	end
	-- One Gift at a time: an older unopened one opens first.
	TreasureService.OpenGift(player)

	local areaId = TreasureService.PlayerArea(player)
	local gift: PendingGift = { roll = roll(areaId, isMega, false, data.Pity), model = nil, opened = false }
	pendingGifts[player] = gift

	local root = rootPart(player)
	if root then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		local feet = root.Position - Vector3.new(0, 1.8, 0) + look * Config.Gifts.FeetOffset
		local cf = CFrame.lookAt(feet, feet + look)
		local model = buildGiftModel(player, cf)
		gift.model = model
		model.Parent = giftFolder
		local box = model.PrimaryPart :: BasePart
		box.Touched:Connect(function(hit)
			if Players:GetPlayerFromCharacter(hit.Parent) == player then
				TreasureService.OpenGift(player)
			end
		end)
		events.GiftReady:FireClient(player, feet + Vector3.new(0, Config.Gifts.DropHeight, 0))
	else
		events.GiftReady:FireClient(player, Vector3.zero)
	end
end

---------------------------------------------------------------------------
-- Shared treasures
---------------------------------------------------------------------------

local function removeTreasure(t: SharedTreasure)
	treasures[t.id] = nil
	if t.part.Parent then
		t.part:Destroy()
	end
end

local function tryClaim(t: SharedTreasure, player: Player)
	if t.claimed then
		return
	end
	local root = rootPart(player)
	local data = DataService.Get(player)
	if not root or not data then
		return
	end
	if (root.Position - t.part.Position).Magnitude > Config.Treasure.ClaimDistance then
		return
	end
	if not data.Areas[t.areaId] then
		return
	end
	t.claimed = true
	award(player, t.roll, false)
	events.TreasureClaimed:FireAllClients(t.id, player, t.roll.ornament.Id, t.roll.tier.Id)
	removeTreasure(t)
end

-- Spawn regions in areas that at least one player in the server has unlocked.
local function reachableRegions(): { BasePart }
	local unlocked: { [string]: boolean } = {}
	for _, p in Players:GetPlayers() do
		local data = DataService.Get(p)
		if data then
			for areaId, on in data.Areas do
				if on then
					unlocked[areaId] = true
				end
			end
		end
	end
	local out = {}
	for _, inst in CollectionService:GetTagged(Config.Tags.TreasureSpawn) do
		local areaId = inst:GetAttribute("AreaId")
		if inst:IsA("BasePart") and type(areaId) == "string" and unlocked[areaId] then
			table.insert(out, inst)
		end
	end
	return out
end

local function randomPointOn(region: BasePart): Vector3
	local half = region.Size / 2
	local x = rng:NextNumber(-half.X, half.X) * 0.9
	local z = rng:NextNumber(-half.Z, half.Z) * 0.9
	return region.CFrame:PointToWorldSpace(Vector3.new(x, half.Y + 1.6, z))
end

local function spawnTreasures(isMega: boolean)
	local regions = reachableRegions()
	if #regions == 0 then
		return
	end
	local count = if isMega then Config.Treasure.SharedPerMegaShake else Config.Treasure.SharedPerShake
	for _ = 1, count do
		local region = regions[rng:NextInteger(1, #regions)]
		local areaId = region:GetAttribute("AreaId") :: string
		local id = HttpService:GenerateGUID(false)
		local r = roll(areaId, isMega, true, nil)
		local position = randomPointOn(region)
		local part = buildTreasurePart(id, r, position)
		local t: SharedTreasure = { id = id, roll = r, areaId = areaId, part = part, claimed = false }
		treasures[id] = t
		part.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				tryClaim(t, player)
			end
		end)
		part.Parent = treasureFolder
		events.TreasureSpawned:FireAllClients(id, r.tier.Id, position)
		if r.tier.Banner then
			events.Banner:FireAllClients(
				`A {r.tier.Name} treasure fell in {AREA_BY_ID[areaId].Name}! Run!`,
				r.tier.Id
			)
		end
		task.delay(Config.Treasure.DespawnAfter, function()
			if treasures[id] and not t.claimed then
				removeTreasure(t)
				events.TreasureRemoved:FireAllClients(id)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Boot
---------------------------------------------------------------------------

local function onStateChanged(state: string, _endsAt: number?, _shakeIndex: number?, isMega: boolean?)
	if state == CycleState.TreasureRain then
		local mega = isMega == true
		for _, player in Players:GetPlayers() do
			task.spawn(giveGift, player, mega)
		end
		spawnTreasures(mega)
	elseif state == CycleState.Collect then
		-- Open any Gift nobody touched so it is never lost.
		for player in pendingGifts do
			task.spawn(TreasureService.OpenGift, player)
		end
	end
end

function TreasureService.Init()
	for _, name in
		{
			Remotes.Events.GiftReady,
			Remotes.Events.GiftOpened,
			Remotes.Events.TreasureSpawned,
			Remotes.Events.TreasureClaimed,
			Remotes.Events.TreasureRemoved,
			Remotes.Events.Banner,
			Remotes.Events.RequestOpenGift,
		}
	do
		events[name] = Remotes.Event(name)
	end
	treasureFolder = Instance.new("Folder")
	treasureFolder.Name = "Treasures"
	treasureFolder.Parent = workspace
	giftFolder = Instance.new("Folder")
	giftFolder.Name = "Gifts"
	giftFolder.Parent = workspace
end

function TreasureService.Start()
	events.RequestOpenGift.OnServerEvent:Connect(function(player)
		TreasureService.OpenGift(player)
	end)

	DataService.OnPlayerReady(TreasureService.RefreshGlobeAttributes)

	Players.PlayerRemoving:Connect(function(player)
		-- Best effort: open a pending Gift while the profile may still be loaded.
		TreasureService.OpenGift(player)
		pendingGifts[player] = nil
	end)

	local CycleService = require(Services.CycleService) :: any
	if type(CycleService.OnStateChanged) == "function" then
		CycleService.OnStateChanged(onStateChanged)
	else
		warn("[TreasureService] CycleService.OnStateChanged missing; Gifts and treasures will not drop")
	end
end

-- Test hook for Studio command bar: TreasureService.DebugRain(true)
function TreasureService.DebugRain(isMega: boolean?)
	onStateChanged(CycleState.TreasureRain, nil, nil, isMega == true)
end

return TreasureService
