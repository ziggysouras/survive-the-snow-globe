--!strict
-- OWNER: money thread.
-- Game passes and dev products with ProcessReceipt (idempotent via PurchaseHistory). Never sells odds or survival.
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.

local MonetizationService = {}

function MonetizationService.Init() end

function MonetizationService.Start() end

return MonetizationService
