--!strict
-- OWNER: core thread.
-- Config.Toss.TossDelay seconds into each Shake: holds lock, holders survive (+1 streak), everyone else gets tossed.
-- Tossed = an arcing, tumbling flight to a TossLanding point, 2 s dizzy, and half the satchel spills where they stood.
-- Coins, ornaments and the shelf are never touched. A Snow Angel charge keeps the satchel.
-- Others call: OnTossed(fn(player, lostSnowflakes)), StreakMultiplier(player).
-- While flying/dizzy the character has attributes Tossing = true and Dizzy = true (FX can show stars).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CoreMath = require(script.Parent.Parent.Lib.CoreMath)

local TossService = {}

local DataService
local HoldSpotService
local SnowflakeService
local ShopService
local MonetizationService

local rng = Random.new()
local tossedListeners: { (Player, number) -> () } = {}
local tossedEvent: RemoteEvent
local survivedEvent: RemoteEvent
local cycleToken = 0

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

function TossService.StreakMultiplier(player: Player): number
	local m = call(ShopService, "StreakMultiplier", player)
	if type(m) == "number" then
		return m
	end
	local session = DataService and DataService.Session(player)
	return CoreMath.StreakMultiplier(
		if session then session.Streak else 0,
		Config.Streak.StepMultiplier,
		Config.Streak.MaxMultiplier
	)
end

local function landingPoint(): Vector3
	local candidates: { BasePart } = {}
	for _, tag in { Config.Tags.TossLanding, Config.Tags.PlayerSpawn } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
				table.insert(candidates, inst)
			end
		end
		if #candidates > 0 then
			break
		end
	end
	if #candidates == 0 then
		for _, inst in workspace:GetDescendants() do
			if inst:IsA("SpawnLocation") then
				table.insert(candidates, inst)
			end
		end
	end
	if #candidates == 0 then
		return Vector3.new(rng:NextNumber(-20, 20), 5, rng:NextNumber(-20, 20))
	end
	local part = candidates[rng:NextInteger(1, #candidates)]
	-- Somewhere on the top face, kept a little in from the edges.
	local hx, hz = math.max(0, part.Size.X / 2 - 2), math.max(0, part.Size.Z / 2 - 2)
	return part.CFrame:PointToWorldSpace(
		Vector3.new(rng:NextNumber(-hx, hx), part.Size.Y / 2, rng:NextNumber(-hz, hz))
	)
end

local function fly(player: Player, root: BasePart, hum: Humanoid)
	local char = player.Character :: Model
	char:SetAttribute("Tossing", true)
	char:SetAttribute("Dizzy", true)
	root.Anchored = true

	local from = root.Position
	local ground = landingPoint()
	local to = ground + Vector3.new(0, hum.HipHeight + root.Size.Y / 2, 0)
	local duration = Config.Toss.TweenTime
	local spinX = rng:NextNumber(2, 3.5) * math.pi * 2
	local spinY = rng:NextNumber(1, 2) * math.pi * 2
	local started = os.clock()
	while root.Parent do
		local t = math.min((os.clock() - started) / duration, 1)
		local pos = from:Lerp(to, t) + Vector3.new(0, CoreMath.ArcHeight(t, Config.Toss.ArcHeight), 0)
		local tumble = if t < 1 then CFrame.Angles(spinX * t, spinY * t, 0) else CFrame.identity
		root.CFrame = CFrame.new(pos) * tumble
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if not root.Parent then
		return
	end
	-- Land facing a random way, then a short dizzy moment.
	root.CFrame = CFrame.new(to) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	char:SetAttribute("Tossing", nil)
	task.wait(Config.Toss.DizzyTime)
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
	end
	if char.Parent then
		char:SetAttribute("Dizzy", nil)
	end
end

local function bumpStats(player: Player, survived: boolean)
	DataService.Update(player, "Stats", function(stats)
		stats.Shakes += 1
		if survived then
			stats.Survived += 1
		else
			stats.Tossed += 1
		end
		return stats
	end)
end

local function survive(player: Player)
	local streak = 0
	DataService.UpdateSession(player, "Streak", function(old)
		streak = old + 1
		return streak
	end)
	DataService.Update(player, "BestStreak", function(old)
		return math.max(old, streak)
	end)
	bumpStats(player, true)
	survivedEvent:FireClient(player, streak, TossService.StreakMultiplier(player))
end

local function toss(player: Player, root: BasePart, hum: Humanoid)
	local session = DataService.Session(player)
	if not session then
		return
	end
	local from = root.Position
	local wouldLose = CoreMath.SpillAmount(session.Satchel, Config.Toss.SatchelLossFraction)
	local saved = wouldLose > 0 and call(MonetizationService, "ConsumeSnowAngel", player) == true
	local lost = 0
	if not saved and wouldLose > 0 then
		lost = SnowflakeService.RemoveFromSatchel(player, wouldLose)
		SnowflakeService.Spill(from, lost)
	end
	DataService.UpdateSession(player, "Streak", function()
		return 0
	end)
	bumpStats(player, false)
	tossedEvent:FireClient(player, lost, saved)
	for _, fn in tossedListeners do
		task.spawn(fn, player, lost)
	end
	fly(player, root, hum)
end

local function resolveShake(token: number)
	if token ~= cycleToken then
		return
	end
	HoldSpotService.LockHolds()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 or not DataService.Session(player) then
			continue
		end
		if char:GetAttribute("Tossing") then
			continue
		end
		if HoldSpotService.IsHolding(player) then
			task.spawn(survive, player)
		else
			task.spawn(toss, player, root, hum)
		end
	end
end

function TossService.Init()
	tossedEvent = Remotes.Event(Remotes.Events.Tossed)
	survivedEvent = Remotes.Event(Remotes.Events.ShakeSurvived)
end

function TossService.Start()
	DataService = require(script.Parent.DataService) :: any
	HoldSpotService = require(script.Parent.HoldSpotService) :: any
	SnowflakeService = require(script.Parent.SnowflakeService) :: any
	ShopService = require(script.Parent.ShopService) :: any
	MonetizationService = require(script.Parent.MonetizationService) :: any
	local CycleService = require(script.Parent.CycleService) :: any

	CycleService.OnStateChanged(function(state: string)
		cycleToken += 1
		if state == CycleState.Shake then
			local token = cycleToken
			task.delay(Config.Toss.TossDelay, resolveShake, token)
		end
	end)
end

function TossService.OnTossed(fn: (Player, number) -> ())
	table.insert(tossedListeners, fn)
end

return TossService
