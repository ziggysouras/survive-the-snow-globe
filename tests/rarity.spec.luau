-- Run: lune run tests/rarity.spec.luau
local Rarity = require("../src/shared/Rarity")
local Ornaments = require("../src/shared/Ornaments")

local failures = 0
local function check(cond: boolean, msg: string)
	if not cond then
		failures += 1
		print("FAIL: " .. msg)
	end
end

-- Seeded so results are repeatable (Lune has no Roblox Random).
math.randomseed(12345)
local function rng(): number
	return math.random()
end

-- Base chances sum to 1 (Secret excluded outside Mega shared drops).
local w = Rarity.Weights({})
local sum = 0
for _, v in w do
	sum += v
end
check(math.abs(sum - 1) < 1e-9, "base weights sum to 1, got " .. sum)
check(w.Secret == 0, "Secret cannot drop outside Mega shared drops")
check(
	Rarity.Weights({ isMega = true, isSharedDrop = true }).Secret > 0,
	"Secret can drop in Mega shared drops"
)

-- Simulated frequencies are close to the table.
local N = 400000
local counts = {}
for _ = 1, N do
	local t = Rarity.Roll(rng, {})
	counts[t.Id] = (counts[t.Id] or 0) + 1
end
local function near(id: string, expected: number, tol: number)
	local got = (counts[id] or 0) / N
	check(math.abs(got - expected) <= tol, `{id}: expected ~{expected}, got {got}`)
end
near("Frosty", 0.62, 0.005)
near("Sparkly", 0.25, 0.005)
near("Glacier", 0.09, 0.003)
near("DiamondIce", 0.034, 0.002)

-- Area and Mega multipliers.
check(math.abs(Rarity.Weights({ areaMultiplier = 2 }).Aurora - 0.011) < 1e-9, "Workshop doubles Aurora")
check(math.abs(Rarity.Weights({ isMega = true }).DiamondIce - 0.068) < 1e-9, "Mega doubles Diamond Ice")

-- Pity: the 40th Gift is always Diamond Ice or better.
for _ = 1, 2000 do
	local t = Rarity.Roll(rng, { pity = Rarity.PityLimit - 1 })
	check(t.Rank >= 4, "pity roll gave " .. t.Id)
end
-- Walk 40 gifts from 0; a Diamond Ice+ must appear.
for _ = 1, 500 do
	local pity, got = 0, false
	for _ = 1, Rarity.PityLimit do
		local t = Rarity.Roll(rng, { pity = pity })
		pity = Rarity.NextPity(pity, t)
		if t.Rank >= 4 then
			got = true
			break
		end
	end
	check(got, "no Diamond Ice+ within PityLimit gifts")
end

-- Ornaments: 25 total, 21 main, every area/tier pool non-empty.
check(#Ornaments.List == 25, "25 ornaments, got " .. #Ornaments.List)
check(Ornaments.MainCount == 21, "21 main ornaments, got " .. Ornaments.MainCount)
for _, area in { "Village", "Forest", "Workshop" } do
	for _, tier in { "Frosty", "Sparkly", "Glacier", "DiamondIce", "Aurora", "Cosmic", "Secret" } do
		check(#Ornaments.Pool(area, tier) > 0, `empty pool {area}/{tier}`)
	end
end
local shelf = {}
for _, o in Ornaments.List do
	if o.Main then
		shelf[o.Id] = 1
	end
end
check(Ornaments.HasGoldenGlobe(shelf), "full main shelf earns Golden Globe")
shelf.MusicBox = nil
check(not Ornaments.HasGoldenGlobe(shelf), "missing one main ornament: no Golden Globe")

if failures > 0 then
	error(`{failures} rarity checks failed`)
end
print("rarity.spec: all checks passed")
