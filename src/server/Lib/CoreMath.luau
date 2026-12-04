--!strict
-- OWNER: core thread. Pure math for the core loop (no Roblox APIs) so Lune tests can run it.
-- Callers pass numbers from Shared.Config; nothing here is a tunable.

local CoreMath = {}

-- How many hold spots glow this round: ceil(players * ratio), at least minActive, never more than exist.
function CoreMath.ActiveSpotCount(
	players: number,
	spotCount: number,
	ratio: number,
	minActive: number
): number
	if spotCount <= 0 then
		return 0
	end
	local wanted = math.max(minActive, math.ceil(players * ratio))
	return math.clamp(wanted, 0, spotCount)
end

-- Survive streak multiplier: 1 + step per shake survived, capped.
function CoreMath.StreakMultiplier(streak: number, step: number, max: number): number
	return math.min(1 + math.max(0, streak) * step, max)
end

-- Snowflakes lost on a toss (rounded down, so 1 snowflake is never lost).
function CoreMath.SpillAmount(satchel: number, fraction: number): number
	return math.floor(math.max(0, satchel) * fraction)
end

-- Splits a spill into at most maxPieces pickups whose values add up exactly to amount.
function CoreMath.SplitSpill(amount: number, maxPieces: number): { number }
	local pieces = {}
	if amount <= 0 or maxPieces <= 0 then
		return pieces
	end
	local count = math.min(amount, maxPieces)
	local base = amount // count
	local extra = amount - base * count
	for i = 1, count do
		pieces[i] = base + (if i <= extra then 1 else 0)
	end
	return pieces
end

-- Picks k distinct indexes from 1..n using rng() in [0, 1). Partial Fisher-Yates.
function CoreMath.PickDistinct(n: number, k: number, rng: () -> number): { number }
	local pool = table.create(n)
	for i = 1, n do
		pool[i] = i
	end
	local picked = {}
	for i = 1, math.min(k, n) do
		local j = i + math.floor(rng() * (n - i + 1))
		pool[i], pool[j] = pool[j], pool[i]
		picked[i] = pool[i]
	end
	return picked
end

-- Height of a simple toss arc at t in [0, 1] (0 at both ends, peak at t = 0.5).
function CoreMath.ArcHeight(t: number, peak: number): number
	return 4 * peak * t * (1 - t)
end

return table.freeze(CoreMath)
