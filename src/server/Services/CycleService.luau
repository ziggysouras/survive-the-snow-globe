--!strict
-- OWNER: core thread.
-- Runs the 75 s loop (Collect, Warning, Shake, TreasureRain) and fires CycleChanged.
-- Other services: CycleService.OnStateChanged(fn) where fn(state, endsAt, shakeIndex, isMega)
-- gets the same arguments as the CycleChanged remote. CycleService.CurrentState() returns the state string.
-- shakeIndex is this cycle's shake number (1-based, known from Collect so the HUD can say "Mega Shake next!").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Listener = (state: string, endsAt: number, shakeIndex: number, isMega: boolean) -> ()

local CycleService = {}

local listeners: { Listener } = {}
local state: string = CycleState.Collect
local endsAt = 0
local shakeIndex = 0
local isMega = false
local cycleChanged: RemoteEvent

local DURATIONS: { [string]: number } = {
	[CycleState.Collect] = Config.Cycle.Collect,
	[CycleState.Warning] = Config.Cycle.Warning,
	[CycleState.Shake] = Config.Cycle.Shake,
	[CycleState.TreasureRain] = Config.Cycle.TreasureRain,
}

local function enter(newState: string)
	state = newState
	endsAt = workspace:GetServerTimeNow() + DURATIONS[newState]
	cycleChanged:FireAllClients(state, endsAt, shakeIndex, isMega)
	for _, fn in listeners do
		task.spawn(fn, state, endsAt, shakeIndex, isMega)
	end
end

local function waitUntil(t: number)
	while workspace:GetServerTimeNow() < t do
		task.wait(math.min(0.25, t - workspace:GetServerTimeNow()))
	end
end

local function runLoop()
	-- Hold the first cycle until someone is here, so a solo tester starts at the top of Collect.
	if #Players:GetPlayers() == 0 then
		Players.PlayerAdded:Wait()
	end
	while true do
		shakeIndex += 1
		isMega = shakeIndex % Config.Cycle.MegaEvery == 0
		for _, s in CycleState.Order do
			enter(s)
			waitUntil(endsAt)
		end
	end
end

function CycleService.Init()
	cycleChanged = Remotes.Event(Remotes.Events.CycleChanged)
end

function CycleService.Start()
	-- Late joiners get the current phase right away.
	Players.PlayerAdded:Connect(function(player)
		if endsAt > 0 then
			cycleChanged:FireClient(player, state, endsAt, shakeIndex, isMega)
		end
	end)
	task.spawn(runLoop)
end

function CycleService.OnStateChanged(fn: Listener)
	table.insert(listeners, fn)
end

function CycleService.CurrentState(): string
	return state
end

-- endsAt (server time), shakeIndex, isMega for the current phase.
function CycleService.Info(): (number, number, boolean)
	return endsAt, shakeIndex, isMega
end

return CycleService
