--!strict
-- OWNER: core thread.
-- Spawns glowing snowflakes in SnowflakeSpawn regions and scoops them into the satchel (session) when a player walks near.
-- Scoop radius = Config.Snowflakes.PickupRadius + magnet radius. Satchel is capped. Toss spills come back here as pickups.
-- Others call: AddToSatchel(player, n) -> added, TakeSatchel(player) -> n, SatchelCap(player), Spill(position, amount).
-- Selling (RequestSell) belongs to ShopService, which should empty the satchel with TakeSatchel.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CoreMath = require(script.Parent.Parent.Lib.CoreMath)

type Flake = { part: BasePart, value: number, spill: boolean, label: TextLabel? }

local SnowflakeService = {}

local DataService
local ShopService
local MonetizationService

local rng = Random.new()
local folder: Folder
local flakes: { [BasePart]: Flake } = {}
local normalCount = 0
local lastFullNotice: { [Player]: number } = {}
local pendingStats: { [Player]: number } = {}
local notify: RemoteEvent
local warnedFallback = false

local S = Config.Snowflakes
local ICE_BLUE = Color3.fromRGB(150, 215, 255)

-- Hook with a fallback, so core works before the chase/money threads' code lands.
local function call(mod: any, name: string, ...: any): any
	local fn = mod and mod[name]
	if type(fn) == "function" then
		local ok, result = pcall(fn, ...)
		if ok then
			return result
		end
	end
	return nil
end

function SnowflakeService.SatchelCap(player: Player): number
	local cap = call(ShopService, "SatchelCap", player)
	if type(cap) == "number" then
		return cap
	end
	local data = DataService and DataService.Get(player)
	local level = if data then data.Upgrades.Satchel else 1
	local levels = Config.Upgrades.Satchel.Levels
	local base = levels[math.clamp(level, 1, #levels)]
	local mult = call(MonetizationService, "SatchelCapMultiplier", player)
	return base * (if type(mult) == "number" then mult else 1)
end

local function magnetRadius(player: Player): number
	local r = call(ShopService, "MagnetRadius", player)
	if type(r) == "number" then
		return r
	end
	local data = DataService and DataService.Get(player)
	local level = if data then data.Upgrades.Magnet else 1
	local levels = Config.Upgrades.Magnet.Levels
	return levels[math.clamp(level, 1, #levels)]
end

local function makeFlakePart(position: Vector3, value: number, spill: boolean): (BasePart, TextLabel?)
	local part = Instance.new("Part")
	part.Name = if spill then "SpilledSnow" else "Snowflake"
	part.Size = Vector3.new(1, 1, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = position

	local size = if spill then 4 else 3
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size, size)
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.ResetOnSpawn = false
	gui.Parent = part

	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 1)
	icon.Text = "❄️"
	icon.TextScaled = true
	icon.TextColor3 = Config.Style.Colors.Snow
	icon.Font = Config.Style.Font
	icon.Parent = gui

	local label: TextLabel? = nil
	if spill then
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0)
		l.Position = UDim2.fromScale(0.5, 0.8)
		l.Size = UDim2.fromScale(1.2, 0.45)
		l.Text = `+{value}`
		l.TextScaled = true
		l.Font = Config.Style.Font
		l.TextColor3 = Config.Style.Colors.Gold
		l.TextStrokeColor3 = Config.Style.Colors.Ink
		l.TextStrokeTransparency = 0
		l.Parent = gui
		label = l
	end

	local light = Instance.new("PointLight")
	light.Color = if spill then Config.Style.Colors.Gold else ICE_BLUE
	light.Brightness = 1.5
	light.Range = 7
	light.Parent = part

	part.Parent = folder
	return part, label
end

local function regions(): ({ BasePart }, number)
	local list, total = {}, 0
	for _, inst in CollectionService:GetTagged(Config.Tags.SnowflakeSpawn) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			table.insert(list, inst)
			total += inst.Size.X * inst.Size.Z
		end
	end
	return list, total
end

local function groundAt(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
	return if hit then hit.Position.Y else 0
end

local function randomSpawnPoint(): Vector3
	local list, total = regions()
	if #list > 0 then
		local pick = rng:NextNumber() * total
		local region = list[#list]
		for _, r in list do
			pick -= r.Size.X * r.Size.Z
			if pick <= 0 then
				region = r
				break
			end
		end
		-- Skip points inside a prop (a tower, a gift box): a flake there could never be scooped
		-- and would sit in the MaxOnMap budget forever. Retry a few times, then accept the last point.
		local point = Vector3.zero
		for _ = 1, 6 do
			local local_ = Vector3.new(
				(rng:NextNumber() - 0.5) * region.Size.X,
				region.Size.Y / 2,
				(rng:NextNumber() - 0.5) * region.Size.Z
			)
			point = region.CFrame:PointToWorldSpace(local_)
			if groundAt(point.X, point.Z) <= point.Y + 1 then
				break
			end
		end
		return point + Vector3.new(0, S.HoverHeight, 0)
	end
	if not warnedFallback then
		warnedFallback = true
		warn("[SnowflakeService] no SnowflakeSpawn parts tagged; spawning around the origin for testing")
	end
	local angle = rng:NextNumber() * math.pi * 2
	local dist = math.sqrt(rng:NextNumber()) * S.FallbackRadius
	local x, z = math.cos(angle) * dist, math.sin(angle) * dist
	return Vector3.new(x, groundAt(x, z) + S.HoverHeight, z)
end

local function spawnFlake()
	local part = makeFlakePart(randomSpawnPoint(), 1, false)
	flakes[part] = { part = part, value = 1, spill = false }
	normalCount += 1
end

local function removeFlake(f: Flake)
	flakes[f.part] = nil
	if not f.spill then
		normalCount -= 1
	end
	f.part:Destroy()
end

local function setSatchel(player: Player, fn: (number) -> number)
	DataService.UpdateSession(player, "Satchel", fn)
end

-- Adds up to n snowflakes, respecting the cap. Returns how many went in.
function SnowflakeService.AddToSatchel(player: Player, n: number): number
	local session = DataService.Session(player)
	if not session or n <= 0 then
		return 0
	end
	local room = math.max(0, SnowflakeService.SatchelCap(player) - session.Satchel)
	local added = math.min(room, math.floor(n))
	if added > 0 then
		setSatchel(player, function(old)
			return old + added
		end)
		pendingStats[player] = (pendingStats[player] or 0) + added
	end
	return added
end

-- Empties the satchel and returns how many snowflakes were in it (ShopService sells these).
function SnowflakeService.TakeSatchel(player: Player): number
	local session = DataService.Session(player)
	if not session or session.Satchel <= 0 then
		return 0
	end
	local n = session.Satchel
	setSatchel(player, function()
		return 0
	end)
	return n
end

-- Removes n snowflakes from the satchel (toss). Returns how many were removed.
function SnowflakeService.RemoveFromSatchel(player: Player, n: number): number
	local session = DataService.Session(player)
	if not session then
		return 0
	end
	local removed = math.clamp(math.floor(n), 0, session.Satchel)
	if removed > 0 then
		setSatchel(player, function(old)
			return old - removed
		end)
	end
	return removed
end

-- Scatters amount snowflakes as pickups around position. Anyone can scoop them.
function SnowflakeService.Spill(position: Vector3, amount: number)
	for _, value in CoreMath.SplitSpill(amount, Config.Toss.SpillPieces) do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = 2 + rng:NextNumber() * (Config.Toss.SpillRadius - 2)
		local x, z = position.X + math.cos(angle) * dist, position.Z + math.sin(angle) * dist
		local pos = Vector3.new(x, groundAt(x, z) + S.HoverHeight, z)
		local part, label = makeFlakePart(pos, value, true)
		local f: Flake = { part = part, value = value, spill = true, label = label }
		flakes[part] = f
		task.delay(Config.Toss.SpillDespawn, function()
			if flakes[part] then
				removeFlake(f)
			end
		end)
	end
end

local function flakeMultiplier(): number
	local m = call(MonetizationService, "SnowflakeMultiplier")
	return if type(m) == "number" then m else 1
end

local function scan()
	local now = os.clock()
	local snowDay = flakeMultiplier()
	for _, player in Players:GetPlayers() do
		local session = DataService.Session(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not session or not root or (char :: Model):GetAttribute("Tossing") then
			continue
		end
		local radius = S.PickupRadius + magnetRadius(player)
		local r2 = radius * radius
		local pos = root.Position
		local room = SnowflakeService.SatchelCap(player) - session.Satchel
		local gained = 0
		for part, f in flakes do
			local d = part.Position - pos
			if d.X * d.X + d.Y * d.Y + d.Z * d.Z > r2 then
				continue
			end
			if room <= 0 then
				if now - (lastFullNotice[player] or -math.huge) >= S.FullNotifyCooldown then
					lastFullNotice[player] = now
					notify:FireClient(player, "Satchel full! Sell at the Toy Shop!", "Info")
				end
				break
			end
			-- Snow Day doubles fresh snowflakes; spilled ones are already counted.
			local worth = if f.spill then f.value else f.value * snowDay
			local take = math.min(room, worth)
			room -= take
			gained += take
			if take >= worth then
				removeFlake(f)
			elseif f.spill then
				f.value -= take
				if f.label then
					f.label.Text = `+{f.value}`
				end
			end
		end
		if gained > 0 then
			setSatchel(player, function(old)
				return old + gained
			end)
			pendingStats[player] = (pendingStats[player] or 0) + gained
		end
	end
end

local function flushStats()
	for player, n in pendingStats do
		DataService.Update(player, "Stats", function(stats)
			stats.SnowflakesCollected += n
			return stats
		end)
	end
	table.clear(pendingStats)
end

function SnowflakeService.Init()
	notify = Remotes.Event(Remotes.Events.Notify)
	folder = Instance.new("Folder")
	folder.Name = "Snowflakes"
	folder.Parent = workspace
end

function SnowflakeService.Start()
	DataService = require(script.Parent.DataService) :: any
	ShopService = require(script.Parent.ShopService) :: any
	MonetizationService = require(script.Parent.MonetizationService) :: any

	Players.PlayerRemoving:Connect(function(player)
		lastFullNotice[player] = nil
		pendingStats[player] = nil
	end)

	task.wait(1) -- let the map's tags load
	for _ = 1, S.MaxOnMap do
		spawnFlake()
	end

	task.spawn(function()
		while true do
			task.wait(S.RespawnInterval)
			if normalCount < S.MaxOnMap then
				spawnFlake()
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			flushStats()
		end
	end)
	while true do
		task.wait(S.PickupCheckInterval)
		scan()
	end
end

return SnowflakeService
