--!strict
-- OWNER: money thread.
-- Free daily Advent Gift until 25 Dec (UTC days). RequestClaimAdvent.
-- The Gift is a normal free roll (TreasureService.GrantFreeGift): no Robux, no better odds.
-- Contract: read numbers from Shared.Config, names from Shared.Remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Advent = require(script.Parent.Parent.Lib.Advent)
local DataService = require(script.Parent.DataService)
local TreasureService = require(script.Parent.TreasureService)

local AdventService = {}

local CLAIM_COOLDOWN = 1 -- seconds between requests from one player
local lastRequest: { [Player]: number } = {}
local notify: RemoteEvent

-- Returns true when the Gift was handed out.
function AdventService.Claim(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local now = workspace:GetServerTimeNow()
	local why = Advent.Refusal(data.Advent, now, Config.Advent.Month, Config.Advent.LastDay)
	if why then
		notify:FireClient(
			player,
			if why == "Already claimed"
				then "Come back tomorrow for your next Gift!"
				else "The Advent Calendar is closed.",
			"Info"
		)
		return false
	end
	-- Record first (no yield between check and record), so a double tap can't claim twice.
	DataService.Update(player, "Advent", function(state)
		Advent.Record(state, now)
		return state
	end)
	if not TreasureService.GrantFreeGift(player) then
		-- Give the day back so the player isn't charged for a Gift that never came.
		DataService.Update(player, "Advent", function(state)
			state.Claimed[Advent.DayKey(now)] = nil
			state.LastClaimDay = Advent.DayNumber(now) - 1
			return state
		end)
		return false
	end
	DataService.Save(player)
	return true
end

function AdventService.Init()
	notify = Remotes.Event(Remotes.Events.Notify)
end

function AdventService.Start()
	Remotes.Event(Remotes.Events.RequestClaimAdvent).OnServerEvent:Connect(function(player)
		local now = os.clock()
		if now - (lastRequest[player] or -math.huge) < CLAIM_COOLDOWN then
			return
		end
		lastRequest[player] = now
		AdventService.Claim(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return AdventService
