--!strict
-- OWNER: core thread.
-- On Shake end: tosses non-holders to TossLanding points, spills half the satchel, updates streak (x1.1 per survive, max x2).
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.

local TossService = {}

function TossService.Init() end

function TossService.Start() end

return TossService
