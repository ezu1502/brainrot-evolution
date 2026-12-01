--!strict
--[[
	Non-negative big number: value = m * 10^e.

	Invariants of every value returned by this module:
	  * zero is exactly { m = 0, e = 0 };
	  * otherwise 1 <= m < 10, with m rounded to 15 significant digits;
	  * e is an integer within [-MAX_EXPONENT, MAX_EXPONENT];
	  * the table is frozen.

	The 15 digit rounding keeps integers below 10^15 exact through add, sub
	and mul, so "100 earned one at a time" really equals 100. This is not
	arbitrary precision: anything beyond the 15th digit is discarded.

	Values are plain tables (no metatable) so they survive remotes unchanged.
	Use serialize/deserialize for persistence and for untrusted input.

	Functions expect values created by this module. Invalid constructor input,
	negative results, division by zero and exponent overflow raise errors.
]]

export type BigNum = {
	read m: number,
	read e: number,
}

local BigNum = {}

-- Largest integer a Luau number represents without gaps (2^53 - 1).
local MAX_EXPONENT = 9007199254740991

local DIGITS = 15
local UNIT = 10 ^ (DIGITS - 1) -- mantissa 1.0 as an integer
local LIMIT = 10 ^ DIGITS -- mantissa 10.0 as an integer

BigNum.MAX_EXPONENT = MAX_EXPONENT

local function isFinite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local function isValidExponent(e: number): boolean
	return isFinite(e) and e % 1 == 0 and math.abs(e) <= MAX_EXPONENT
end

-- value * 10^power. Dividing for negative powers is more accurate than
-- multiplying by an inexact 10^-n.
local function shift(value: number, power: number): number
	if power >= 0 then
		return value * 10 ^ power
	end
	return value / 10 ^ -power
end

local function raw(m: number, e: number): BigNum
	return table.freeze({ m = m, e = e })
end

local ZERO = raw(0, 0)
local ONE = raw(1, 0)

BigNum.ZERO = ZERO
BigNum.ONE = ONE

-- Canonical form of value * 10^(exponent + offset).
-- offset is kept apart so it is only added to a small number, which stays
-- exact even when exponent is close to MAX_EXPONENT.
local function normalize(value: number, exponent: number, offset: number): BigNum
	if value == 0 then
		return ZERO
	end

	-- 10^(DIGITS - magnitude) would overflow for tiny and subnormal values.
	if value < 1e-280 then
		value *= 1e300
		offset -= 300
	end

	local magnitude = math.floor(math.log10(value))
	local scaled = shift(value, DIGITS - 1 - magnitude)

	-- log10 can be off by one next to a power of ten (999999999999999 gives
	-- exactly 15). Correct it before rounding, which would hide the error.
	if scaled < UNIT then
		magnitude -= 1
		scaled = shift(value, DIGITS - 1 - magnitude)
	elseif scaled >= LIMIT then
		magnitude += 1
		scaled = shift(value, DIGITS - 1 - magnitude)
	end

	local digits = math.round(scaled)
	if digits >= LIMIT then
		-- Rounding carried into the next power of ten.
		magnitude += 1
		digits = UNIT
	end

	local e = exponent + (offset + magnitude)
	if not isValidExponent(e) then
		error("BigNum: exponent out of range", 3)
	end

	return raw(digits / UNIT, e)
end

-- Mantissa as an exact integer with DIGITS digits.
local function integerMantissa(x: BigNum): number
	return math.round(x.m * UNIT)
end

function BigNum.new(mantissa: number, exponent: number?): BigNum
	local e = exponent or 0
	if not isFinite(mantissa) or mantissa < 0 then
		error("BigNum.new: mantissa must be a finite number >= 0", 2)
	end
	if not isValidExponent(e) then
		error("BigNum.new: exponent must be an integer within the safe range", 2)
	end
	return normalize(mantissa, e, 0)
end

function BigNum.fromNumber(value: number): BigNum
	if not isFinite(value) or value < 0 then
		error("BigNum.fromNumber: value must be a finite number >= 0", 2)
	end
	return normalize(value, 0, 0)
end

-- Converts to a plain number. Too large becomes math.huge. Anything below
-- 1e-307 becomes 0, because Roblox does not reliably keep subnormal numbers.
-- Integers below 10^15 convert exactly.
function BigNum.toNumber(x: BigNum): number
	if x.m == 0 or x.e < -307 then
		return 0
	elseif x.e > 308 then
		return math.huge
	elseif x.e < -280 then
		return x.m / 10 ^ -x.e
	end
	-- Scaling the integer mantissa avoids errors such as 1.09 * 100.
	return shift(integerMantissa(x), x.e - (DIGITS - 1))
end

function BigNum.isZero(x: BigNum): boolean
	return x.m == 0
end

-- Returns -1 if a < b, 0 if equal, 1 if a > b.
function BigNum.compare(a: BigNum, b: BigNum): number
	if a.m == 0 or b.m == 0 then
		if a.m == b.m then
			return 0
		end
		return if a.m == 0 then -1 else 1
	end
	if a.e ~= b.e then
		return if a.e < b.e then -1 else 1
	end
	if a.m ~= b.m then
		return if a.m < b.m then -1 else 1
	end
	return 0
end

function BigNum.eq(a: BigNum, b: BigNum): boolean
	return BigNum.compare(a, b) == 0
end

function BigNum.lt(a: BigNum, b: BigNum): boolean
	return BigNum.compare(a, b) < 0
end

function BigNum.lte(a: BigNum, b: BigNum): boolean
	return BigNum.compare(a, b) <= 0
end

function BigNum.gt(a: BigNum, b: BigNum): boolean
	return BigNum.compare(a, b) > 0
end

function BigNum.gte(a: BigNum, b: BigNum): boolean
	return BigNum.compare(a, b) >= 0
end

function BigNum.add(a: BigNum, b: BigNum): BigNum
	if a.m == 0 then
		return b
	elseif b.m == 0 then
		return a
	end

	local big, small = a, b
	if BigNum.compare(a, b) < 0 then
		big, small = b, a
	end

	local gap = big.e - small.e
	if gap > DIGITS then
		return big
	end

	local sum = integerMantissa(big) + integerMantissa(small) / 10 ^ gap
	return normalize(sum, big.e, 1 - DIGITS)
end

-- a - b. Raises if b > a: callers spending a currency must check first.
function BigNum.sub(a: BigNum, b: BigNum): BigNum
	local order = BigNum.compare(a, b)
	if order < 0 then
		error("BigNum.sub: result would be negative", 2)
	elseif order == 0 then
		return ZERO
	elseif b.m == 0 then
		return a
	end

	local gap = a.e - b.e
	if gap > DIGITS then
		return a
	end

	local difference = integerMantissa(a) - integerMantissa(b) / 10 ^ gap
	return normalize(difference, a.e, 1 - DIGITS)
end

-- a - b clamped at zero, for cases such as damage against remaining HP.
function BigNum.subOrZero(a: BigNum, b: BigNum): BigNum
	if BigNum.compare(a, b) <= 0 then
		return ZERO
	end
	return BigNum.sub(a, b)
end

function BigNum.mul(a: BigNum, b: BigNum): BigNum
	if a.m == 0 or b.m == 0 then
		return ZERO
	end
	return normalize(a.m * b.m, a.e + b.e, 0)
end

function BigNum.div(a: BigNum, b: BigNum): BigNum
	if b.m == 0 then
		error("BigNum.div: division by zero", 2)
	end
	if a.m == 0 then
		return ZERO
	end
	return normalize(a.m / b.m, a.e - b.e, 0)
end

-- a^power for a plain number power. 0^0 is 1; 0^negative raises.
-- Precision of the result's mantissa drops as |a.e * power| grows.
function BigNum.pow(a: BigNum, power: number): BigNum
	if not isFinite(power) then
		error("BigNum.pow: power must be finite", 2)
	end
	if power == 0 then
		return ONE
	end
	if a.m == 0 then
		if power < 0 then
			error("BigNum.pow: zero to a negative power", 2)
		end
		return ZERO
	end

	local scaled = a.e * power
	if not isValidExponent(math.floor(scaled)) then
		error("BigNum.pow: exponent out of range", 2)
	end
	local whole = math.floor(scaled)
	local fraction = scaled - whole

	local mantissaPower = a.m ^ power
	if mantissaPower > 1e-280 and mantissaPower < 1e280 then
		return normalize(mantissaPower * 10 ^ fraction, whole, 0)
	end

	-- m^power does not fit in a number: go through its logarithm.
	local logarithm = power * math.log10(a.m) + fraction
	if not isValidExponent(math.floor(logarithm)) then
		error("BigNum.pow: exponent out of range", 2)
	end
	local logarithmWhole = math.floor(logarithm)
	return normalize(10 ^ (logarithm - logarithmWhole), whole, logarithmWhole)
end

function BigNum.log10(x: BigNum): number
	if x.m == 0 then
		error("BigNum.log10: logarithm of zero", 2)
	end
	return x.e + math.log10(x.m)
end

-- Stable text form, e.g. "2.4e6". Zero is "0e0".
function BigNum.serialize(x: BigNum): string
	return string.format("%.15ge%.0f", x.m, x.e)
end

-- Inverse of serialize. Returns nil for anything that is not exactly a
-- canonical value, so corrupt or hostile data is never silently accepted.
function BigNum.deserialize(data: unknown): BigNum?
	if type(data) ~= "string" or #data > 40 then
		return nil
	end

	local mantissaText, exponentText = string.match(data, "^(%d%.?%d*)e(%-?%d+)$")
	if not mantissaText or not exponentText then
		return nil
	end

	local m = tonumber(mantissaText)
	local e = tonumber(exponentText)
	if not m or not e or not isValidExponent(e) then
		return nil
	end

	if m == 0 then
		return if e == 0 then ZERO else nil
	end
	if m < 1 or m >= 10 then
		return nil
	end

	local result = normalize(m, 0, 0)
	if result.m ~= m or result.e ~= 0 then
		return nil
	end
	return raw(m, e)
end

return table.freeze(BigNum)
