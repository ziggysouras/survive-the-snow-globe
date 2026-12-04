--!strict
-- Pure receipt bookkeeping (no Roblox APIs) so Lune tests can run it.
-- History is a list of PurchaseId strings, oldest first, capped at `limit`.

local Receipts = {}

function Receipts.Has(history: { string }, purchaseId: string): boolean
	return table.find(history, purchaseId) ~= nil
end

-- Adds the id once. Returns false if it was already there (nothing changes).
function Receipts.Record(history: { string }, purchaseId: string, limit: number): boolean
	if Receipts.Has(history, purchaseId) then
		return false
	end
	table.insert(history, purchaseId)
	while #history > limit do
		table.remove(history, 1)
	end
	return true
end

return table.freeze(Receipts)
