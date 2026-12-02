--!strict
-- OWNER: core thread.
-- Picks active HoldSpot parts each Warning (ceil(players*0.4), 2 seats each), handles RequestHold/Release, IsHolding(player).
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.

local HoldSpotService = {}

function HoldSpotService.Init() end

function HoldSpotService.Start() end

return HoldSpotService
