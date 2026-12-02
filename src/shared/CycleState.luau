--!strict
-- The 4 phases of the 75-second shake cycle. Server owns the clock (CycleService);
-- clients only react to Remotes.Events.CycleChanged.
local CycleState = {
	Collect = "Collect",
	Warning = "Warning",
	Shake = "Shake",
	TreasureRain = "TreasureRain",
}

-- Order the server walks through every cycle.
CycleState.Order = { CycleState.Collect, CycleState.Warning, CycleState.Shake, CycleState.TreasureRain }

return table.freeze(CycleState)
