-- Run: lune run tests/advent.spec.luau
local Advent = require("../src/server/Lib/Advent")

local failures = 0
local function check(cond: boolean, msg: string)
	if not cond then
		failures += 1
		print("FAIL: " .. msg)
	end
end

local DAY = 86400
local dec1 = 1796083200 -- 2026-12-01 00:00 UTC
check(Advent.DayKey(0) == "1970-01-01", "epoch key")
check(Advent.DayKey(dec1) == "2026-12-01", "Dec 1 key")
check(Advent.DayKey(dec1 + 13 * DAY + 86399) == "2026-12-14", "end of Dec 14 still Dec 14")
check(Advent.DayKey(dec1 + 31 * DAY) == "2027-01-01", "year rolls over")
check(Advent.DayKey(1709164800) == "2024-02-29", "leap day")

check(Advent.InSeason(dec1, 12, 25), "Dec 1 in season")
check(Advent.InSeason(dec1 + 24 * DAY, 12, 25), "Dec 25 in season")
check(not Advent.InSeason(dec1 + 25 * DAY, 12, 25), "Dec 26 out")
check(not Advent.InSeason(dec1 - 1, 12, 25), "Nov 30 out")

local state = { LastClaimDay = 0, Claimed = {} }
local t = dec1 + 10 * DAY + 3600
check(Advent.Refusal(state, t, 12, 25) == nil, "fresh state can claim")
Advent.Record(state, t)
check(Advent.Refusal(state, t + 100, 12, 25) == "Already claimed", "second claim same day refused")
check(Advent.Refusal(state, t + DAY, 12, 25) == nil, "next day can claim")
check(Advent.Refusal(state, t - DAY, 12, 25) == "Already claimed", "clock going back cannot re-claim")
check(Advent.Refusal(state, dec1 + 40 * DAY, 12, 25) == "Out of season", "January refused")

if failures > 0 then
	error(failures .. " test(s) failed")
end
print("advent: all passed")
