--!strict
-- OWNER: core thread.
-- Runs the 75 s loop (Collect, Warning, Shake, TreasureRain) and fires CycleChanged. Exposes OnStateChanged(fn) and CurrentState().
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.

local CycleService = {}

function CycleService.Init() end

function CycleService.Start() end

return CycleService
