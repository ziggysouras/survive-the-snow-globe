--!strict
-- Pure Advent Calendar rules (no Roblox APIs) so Lune tests can run them.
-- Days are UTC. A claim day is "YYYY-MM-DD" (the key the client also uses) and a day number
-- (whole days since 1970-01-01) for LastClaimDay.

local Advent = {}

local SECONDS_PER_DAY = 86400

function Advent.DayNumber(unixSeconds: number): number
	return math.floor(unixSeconds / SECONDS_PER_DAY)
end

-- Civil date from a day number (Howard Hinnant's algorithm).
function Advent.Date(dayNumber: number): (number, number, number)
	local z = dayNumber + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = (doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) // 365
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local d = doy - (153 * mp + 2) // 5 + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	if m <= 2 then
		y += 1
	end
	return y, m, d
end

function Advent.DayKey(unixSeconds: number): string
	local y, m, d = Advent.Date(Advent.DayNumber(unixSeconds))
	return string.format("%04d-%02d-%02d", y, m, d)
end

-- Open from 1 December to `lastDay` December, every year.
function Advent.InSeason(unixSeconds: number, month: number, lastDay: number): boolean
	local _, m, d = Advent.Date(Advent.DayNumber(unixSeconds))
	return m == month and d <= lastDay
end

export type State = { LastClaimDay: number, Claimed: { [string]: boolean } }

-- Why a claim would be refused, or nil when it is allowed.
function Advent.Refusal(state: State, unixSeconds: number, month: number, lastDay: number): string?
	if not Advent.InSeason(unixSeconds, month, lastDay) then
		return "Out of season"
	end
	if state.Claimed[Advent.DayKey(unixSeconds)] or state.LastClaimDay >= Advent.DayNumber(unixSeconds) then
		return "Already claimed"
	end
	return nil
end

-- Marks today claimed. Call only after Refusal returned nil.
function Advent.Record(state: State, unixSeconds: number)
	state.Claimed[Advent.DayKey(unixSeconds)] = true
	state.LastClaimDay = Advent.DayNumber(unixSeconds)
end

return table.freeze(Advent)
