--!strict
-- OWNER: ui thread. Number formatting for kids: 1,234 and 12.5K.

local Format = {}

function Format.Commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return if n < 0 then "-" .. out else out
end

function Format.Short(n: number): string
	local a = math.abs(n)
	local function trim(x: number, suffix: string): string
		local s = string.format("%.1f", x):gsub("%.0$", "")
		return (if n < 0 then "-" else "") .. s .. suffix
	end
	if a >= 1e9 then
		return trim(a / 1e9, "B")
	elseif a >= 1e6 then
		return trim(a / 1e6, "M")
	elseif a >= 1e5 then
		return trim(a / 1e3, "K")
	end
	return Format.Commas(n)
end

return Format
