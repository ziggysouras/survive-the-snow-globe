--!strict
-- OWNER: chase thread.
-- Toy Shop: RequestSell (satchel to coins x streak), RequestUpgrade, RequestUnlockArea, applies Boots walk speed.
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.
--
-- Read by other services:
--   ShopService.SatchelCap(player)        final carry cap (Satchel level x MonetizationService.SatchelCapMultiplier)
--   ShopService.MagnetRadius(player)      extra pickup radius in studs (Scoop Magnet level)
--   ShopService.WalkSpeed(player)         Boots walk speed
--   ShopService.StreakMultiplier(player)  x1.1 per shake survived, max x2
--
-- Area gates: AreaGate parts (attribute AreaId) are solid walls. Players who unlocked an area walk
-- through its gate. Done with collision groups set on the server, so an exploiter can't open a gate.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)

local ShopService = {}

type UpgradeId = "Satchel" | "Boots" | "Magnet"

local notify: RemoteEvent

-- Collision groups: one per gate area, and one per "how many areas past the first you own".
-- PlayersN can pass the gates of areas 2..N+1.
local GATE_GROUP_PREFIX = "Gate_"
local PLAYER_GROUP_PREFIX = "Players_"

local function gateGroup(areaId: string): string
	return GATE_GROUP_PREFIX .. areaId
end

local function playerGroup(level: number): string
	return PLAYER_GROUP_PREFIX .. level
end

local function say(player: Player, text: string, kind: string)
	notify:FireClient(player, text, kind)
end

local function optional(name: string): any?
	local mod = Services:FindFirstChild(name)
	if not mod or not mod:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, mod)
	return if ok then result else nil
end

local function hasPass(player: Player, passName: string): boolean
	local Monetization = optional("MonetizationService")
	if Monetization and type(Monetization.HasPass) == "function" then
		local ok, result = pcall(Monetization.HasPass, player, passName)
		return ok and result == true
	end
	return false
end

local function level(player: Player, upgrade: UpgradeId): number
	local data = DataService.Get(player)
	local def = Config.Upgrades[upgrade]
	local lv = if data then data.Upgrades[upgrade] or 1 else 1
	return math.clamp(lv, 1, #def.Levels)
end

local function valueOf(player: Player, upgrade: UpgradeId): number
	return Config.Upgrades[upgrade].Levels[level(player, upgrade)]
end

---------------------------------------------------------------------------
-- Public reads
---------------------------------------------------------------------------

function ShopService.SatchelCap(player: Player): number
	-- Final cap: core uses this as-is. Big Satchel comes from MonetizationService (1 when it isn't there).
	local cap = valueOf(player, "Satchel")
	local Monetization = optional("MonetizationService")
	if Monetization and type(Monetization.SatchelCapMultiplier) == "function" then
		local ok, mult = pcall(Monetization.SatchelCapMultiplier, player)
		if ok and type(mult) == "number" then
			cap = math.floor(cap * mult)
		end
	end
	return cap
end

function ShopService.MagnetRadius(player: Player): number
	return valueOf(player, "Magnet")
end

function ShopService.WalkSpeed(player: Player): number
	return valueOf(player, "Boots")
end

function ShopService.StreakMultiplier(player: Player): number
	local session = DataService.Session(player)
	local streak = if session then session.Streak or 0 else 0
	return math.min(Config.Streak.MaxMultiplier, 1 + streak * Config.Streak.StepMultiplier)
end

---------------------------------------------------------------------------
-- Boots and gates on the character
---------------------------------------------------------------------------

-- How many areas past the first this player owns, counting in unlock order.
local function areaLevel(player: Player): number
	local data = DataService.Get(player)
	if not data then
		return 0
	end
	local n = 0
	for i = 2, #Config.Areas do
		if data.Areas[Config.Areas[i].Id] then
			n = i - 1
		else
			break
		end
	end
	return n
end

local function applyCharacter(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = ShopService.WalkSpeed(player)
	end
	local group = playerGroup(areaLevel(player))
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function register(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function setupCollisionGroups()
	local areaCount = #Config.Areas
	for i = 2, areaCount do
		register(gateGroup(Config.Areas[i].Id))
	end
	for lv = 0, areaCount - 1 do
		local pg = playerGroup(lv)
		register(pg)
		for i = 2, areaCount do
			-- Players at level lv own areas 2..lv+1.
			PhysicsService:CollisionGroupSetCollidable(pg, gateGroup(Config.Areas[i].Id), i > lv + 1)
		end
	end
end

local function tagGate(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local areaId = inst:GetAttribute("AreaId")
	for i = 2, #Config.Areas do
		if Config.Areas[i].Id == areaId then
			inst.CollisionGroup = gateGroup(areaId)
			inst.CanCollide = true
			return
		end
	end
end

---------------------------------------------------------------------------
-- Selling
---------------------------------------------------------------------------

local function nearShop(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, inst in CollectionService:GetTagged(Config.Tags.ToyShop) do
		if inst:IsA("BasePart") then
			local localPos = inst.CFrame:PointToObjectSpace(root.Position)
			local half = inst.Size / 2
			local outside = Vector3.new(
				math.max(0, math.abs(localPos.X) - half.X),
				math.max(0, math.abs(localPos.Y) - half.Y),
				math.max(0, math.abs(localPos.Z) - half.Z)
			)
			if outside.Magnitude <= Config.Shop.SellDistance then
				return true
			end
		end
	end
	return false
end

-- Empties the satchel into coins. Returns coins earned (0 when nothing sold).
function ShopService.Sell(player: Player): number
	if not DataService.Get(player) then
		return 0
	end
	if not hasPass(player, "AutoSell") and not nearShop(player) then
		say(player, "Walk to the Toy Shop to sell!", "Info")
		return 0
	end

	local snowflakes = 0
	local Snowflake = optional("SnowflakeService")
	if Snowflake and type(Snowflake.TakeSatchel) == "function" then
		snowflakes = Snowflake.TakeSatchel(player) or 0
	else
		DataService.UpdateSession(player, "Satchel", function(old)
			snowflakes = old or 0
			return 0
		end)
	end
	if snowflakes <= 0 then
		say(player, "Your satchel is empty. Scoop some snowflakes!", "Info")
		return 0
	end

	local coins =
		math.floor(snowflakes * Config.Snowflakes.CoinsPerSnowflake * ShopService.StreakMultiplier(player))
	DataService.AddCoins(player, coins)
	say(player, `+{coins} coins!`, "Success")
	return coins
end

---------------------------------------------------------------------------
-- Upgrades and areas
---------------------------------------------------------------------------

local UPGRADE_NAMES: { [string]: string } = { Satchel = "Satchel", Boots = "Boots", Magnet = "Scoop Magnet" }

function ShopService.Upgrade(player: Player, upgrade: any): boolean
	if type(upgrade) ~= "string" or not Config.Upgrades[upgrade] then
		return false
	end
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local def = Config.Upgrades[upgrade]
	local current = level(player, upgrade :: UpgradeId)
	if current >= #def.Levels then
		say(player, `{UPGRADE_NAMES[upgrade]} is maxed out!`, "Info")
		return false
	end
	local price = def.Prices[current + 1]
	if not DataService.SpendCoins(player, price) then
		say(player, `You need {price - data.Coins} more coins.`, "Error")
		return false
	end
	DataService.Update(player, "Upgrades", function(ups)
		ups[upgrade] = current + 1
		return ups
	end)
	applyCharacter(player)
	say(player, `{UPGRADE_NAMES[upgrade]} upgraded!`, "Success")
	return true
end

function ShopService.UnlockArea(player: Player, areaId: any): boolean
	if type(areaId) ~= "string" then
		return false
	end
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local index
	for i, area in Config.Areas do
		if area.Id == areaId then
			index = i
		end
	end
	if not index then
		return false
	end
	local area = Config.Areas[index]
	if data.Areas[areaId] then
		return false
	end
	-- Unlock in order: Forest before Workshop.
	local previous = Config.Areas[index - 1]
	if previous and not data.Areas[previous.Id] then
		say(player, `Unlock {previous.Name} first!`, "Info")
		return false
	end
	if not DataService.SpendCoins(player, area.Price) then
		say(player, `You need {area.Price - data.Coins} more coins for {area.Name}.`, "Error")
		return false
	end
	DataService.Update(player, "Areas", function(areas)
		areas[areaId] = true
		return areas
	end)
	applyCharacter(player)
	say(player, `{area.Name} unlocked! Better treasure inside!`, "Success")
	return true
end

---------------------------------------------------------------------------
-- Boot
---------------------------------------------------------------------------

function ShopService.Init()
	notify = Remotes.Event(Remotes.Events.Notify)
	setupCollisionGroups()
end

function ShopService.Start()
	for _, gate in CollectionService:GetTagged(Config.Tags.AreaGate) do
		tagGate(gate)
	end
	CollectionService:GetInstanceAddedSignal(Config.Tags.AreaGate):Connect(tagGate)

	Remotes.Event(Remotes.Events.RequestSell).OnServerEvent:Connect(function(player)
		ShopService.Sell(player)
	end)
	Remotes.Event(Remotes.Events.RequestUpgrade).OnServerEvent:Connect(function(player, upgrade)
		ShopService.Upgrade(player, upgrade)
	end)
	Remotes.Event(Remotes.Events.RequestUnlockArea).OnServerEvent:Connect(function(player, areaId)
		ShopService.UnlockArea(player, areaId)
	end)

	DataService.OnPlayerReady(function(player)
		local function onCharacter(character: Model)
			character:WaitForChild("Humanoid", 10)
			applyCharacter(player)
			-- Accessories and tools load after spawn; keep them in the player's group too.
			character.DescendantAdded:Connect(function(d)
				if d:IsA("BasePart") then
					d.CollisionGroup = playerGroup(areaLevel(player))
				end
			end)
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end)
end

return ShopService
