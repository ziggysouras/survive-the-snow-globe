-- Run: lune run tests/core.spec.luau
local CoreMath = require("../src/server/Lib/CoreMath")

local failures = 0
local function check(cond: boolean, msg: string)
	if not cond then
		failures += 1
		print("FAIL: " .. msg)
	end
end

-- Active spots: ceil(players * 0.4), at least 1, never more than exist.
check(CoreMath.ActiveSpotCount(1, 10, 0.4, 1) == 1, "solo gets 1 spot")
check(CoreMath.ActiveSpotCount(2, 10, 0.4, 1) == 1, "2 players get 1 spot")
check(CoreMath.ActiveSpotCount(3, 10, 0.4, 1) == 2, "3 players get 2 spots")
check(CoreMath.ActiveSpotCount(10, 10, 0.4, 1) == 4, "10 players get 4 spots")
check(CoreMath.ActiveSpotCount(30, 5, 0.4, 1) == 5, "capped at spots that exist")
check(CoreMath.ActiveSpotCount(0, 5, 0.4, 1) == 1, "empty server still lights 1")
check(CoreMath.ActiveSpotCount(5, 0, 0.4, 1) == 0, "no spots tagged: 0")
-- With 2 seats per spot, about 1 in 5 players is left over (10 players: 4 spots, 8 seats).
check(CoreMath.ActiveSpotCount(10, 10, 0.4, 1) * 2 == 8, "10 players: 8 seats, 2 get tossed")

-- Streak: x1.1 per survived shake, capped at x2.
check(CoreMath.StreakMultiplier(0, 0.1, 2) == 1, "streak 0 is x1")
check(math.abs(CoreMath.StreakMultiplier(1, 0.1, 2) - 1.1) < 1e-9, "streak 1 is x1.1")
check(math.abs(CoreMath.StreakMultiplier(5, 0.1, 2) - 1.5) < 1e-9, "streak 5 is x1.5")
check(CoreMath.StreakMultiplier(10, 0.1, 2) == 2, "streak 10 is x2")
check(CoreMath.StreakMultiplier(50, 0.1, 2) == 2, "streak caps at x2")
check(CoreMath.StreakMultiplier(-3, 0.1, 2) == 1, "negative streak is x1")

-- Spill: half the satchel, rounded down.
check(CoreMath.SpillAmount(100, 0.5) == 50, "half of 100")
check(CoreMath.SpillAmount(7, 0.5) == 3, "half of 7 rounds down")
check(CoreMath.SpillAmount(1, 0.5) == 0, "1 snowflake is never lost")
check(CoreMath.SpillAmount(0, 0.5) == 0, "empty satchel loses nothing")

-- Split: pieces add up exactly and never exceed the max.
for _, case in { { 50, 8 }, { 3, 8 }, { 1, 8 }, { 1499, 8 }, { 8, 8 }, { 9, 8 } } do
	local amount, maxPieces = case[1], case[2]
	local pieces = CoreMath.SplitSpill(amount, maxPieces)
	local sum = 0
	for _, v in pieces do
		sum += v
		check(v >= 1, `piece of {amount} is at least 1`)
	end
	check(sum == amount, `split of {amount} sums to {sum}`)
	check(#pieces <= maxPieces, `split of {amount} uses at most {maxPieces} pieces`)
end
check(#CoreMath.SplitSpill(0, 8) == 0, "nothing to spill: no pieces")

-- PickDistinct: right count, distinct, in range.
math.randomseed(7)
for _ = 1, 500 do
	local n = math.random(1, 12)
	local k = math.random(0, 14)
	local picked = CoreMath.PickDistinct(n, k, math.random)
	check(#picked == math.min(n, k), "picked count")
	local seen = {}
	for _, i in picked do
		check(i >= 1 and i <= n, "pick in range")
		check(not seen[i], "picks are distinct")
		seen[i] = true
	end
end

-- Arc: grounded at both ends, peak in the middle.
check(CoreMath.ArcHeight(0, 35) == 0 and CoreMath.ArcHeight(1, 35) == 0, "arc ends on the ground")
check(CoreMath.ArcHeight(0.5, 35) == 35, "arc peaks mid-flight")

if failures > 0 then
	error(`{failures} core checks failed`)
end
print("core.spec: all checks passed")
