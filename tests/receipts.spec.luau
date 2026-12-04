-- Run: lune run tests/receipts.spec.luau
local Receipts = require("../src/server/Lib/Receipts")

local failures = 0
local function check(cond: boolean, msg: string)
	if not cond then
		failures += 1
		print("FAIL: " .. msg)
	end
end

local h: { string } = {}
check(not Receipts.Has(h, "a"), "empty history has nothing")
check(Receipts.Record(h, "a", 3), "first record is new")
check(Receipts.Has(h, "a"), "recorded id is found")
check(not Receipts.Record(h, "a", 3), "same receipt twice is not new")
check(#h == 1, "duplicate does not grow history")
Receipts.Record(h, "b", 3)
Receipts.Record(h, "c", 3)
Receipts.Record(h, "d", 3)
check(#h == 3, "history capped at limit")
check(not Receipts.Has(h, "a"), "oldest dropped first")
check(Receipts.Has(h, "d"), "newest kept")

if failures > 0 then
	error(failures .. " test(s) failed")
end
print("receipts: all passed")
