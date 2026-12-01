--!strict
--[[
	Display text for BigNum values, e.g. "999", "2.4M", "10Qa", "1.23e36".

	Always truncates, never rounds up: the UI must not show "1M" to a player
	who has 999999 and cannot afford something that costs 1M.

	Text is for display only. Persist with BigNum.serialize.
]]

local BigNum = require(script.Parent.BigNum)

local NumberFormat = {}

-- PROVISIONAL presentation choice: one suffix per power of 1000, then
-- scientific notation. Appending entries extends the suffixed range.
local SUFFIXES = table.freeze({ "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" })

-- Places the decimal point `decimals` digits from the right of a whole number
-- and drops trailing zeros: (240, 2) -> "2.4".
local function withDecimals(whole: number, decimals: number): string
	local unit = 10 ^ decimals
	local integerText = string.format("%.0f", whole // unit)
	local fraction = whole % unit
	if fraction == 0 then
		return integerText
	end
	local fractionText = string.format("%0" .. decimals .. ".0f", fraction)
	return integerText .. "." .. (string.gsub(fractionText, "0+$", ""))
end

function NumberFormat.short(value: BigNum.BigNum): string
	if BigNum.isZero(value) then
		return "0"
	end

	local e = value.e
	-- The 15 mantissa digits as an exact integer, so truncation is exact.
	local digits = math.round(value.m * 1e14)
	local firstThree = digits // 1e12

	if e < 0 then
		-- Below 1: at most two decimals.
		if e < -2 then
			return "0"
		end
		return withDecimals(digits // 10 ^ (12 - e), 2)
	end

	if e < 3 then
		return withDecimals(firstThree, 2 - e)
	end

	local suffix = SUFFIXES[e // 3]
	if suffix then
		return withDecimals(firstThree, 2 - e % 3) .. suffix
	end

	return withDecimals(firstThree, 2) .. "e" .. string.format("%.0f", e)
end

return table.freeze(NumberFormat)
