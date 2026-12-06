-- Contract tests for ReplicatedStorage.Shared.core.BigNum.
return function(t)
	local BigNum = require(game:GetService("ReplicatedStorage").Shared.core.BigNum)
	local expect = t.expect

	local N = BigNum.fromNumber
	local MAX = BigNum.MAX_EXPONENT

	local function expectParts(value, m, e)
		if value.m ~= m or value.e ~= e then
			error(string.format("expected %.17ge%.0f, got %.17ge%.0f", m, e, value.m, value.e), 2)
		end
	end

	local function expectClose(value, m, e)
		if value.e ~= e or math.abs(value.m - m) > 1e-12 then
			error(string.format("expected about %.15ge%.0f, got %.17ge%.0f", m, e, value.m, value.e), 2)
		end
	end

	-- Construction and normalization

	t.test("zero has a single canonical form", function()
		expectParts(BigNum.ZERO, 0, 0)
		expectParts(N(0), 0, 0)
		expectParts(BigNum.new(0, 500), 0, 0)
		expectParts(N(-0), 0, 0)
	end)

	t.test("normalizes mantissas into [1, 10)", function()
		expectParts(BigNum.new(2400, 3), 2.4, 6)
		expectParts(BigNum.new(0.005), 5, -3)
		expectParts(BigNum.new(10), 1, 1)
		expectParts(N(1), 1, 0)
	end)

	t.test("rounding that carries keeps the mantissa below 10", function()
		-- More digits than a double holds, on purpose: parsed at run time so the
		-- literal is not flagged as truncated.
		expectParts(N(tonumber("999999999999999999") :: number), 1, 18)
		expectParts(N(9.9999999999999999), 1, 1)
	end)

	t.test("keeps integers with 15 digits exact", function()
		expectParts(N(999999999999999), 9.99999999999999, 14)
		expect.equal(BigNum.toNumber(N(999999999999999)), 999999999999999)
	end)

	t.test("is exact on every power of ten in the number range", function()
		for power = -300, 300 do
			local value = N(tonumber("1e" .. power))
			expectParts(value, 1, power)
		end
	end)

	t.test("handles the extremes of the number type", function()
		expect.equal(N(1.7976931348623157e308).e, 308)
		local tiny = N(5e-324)
		expect.equal(tiny.e, -324)
		expect.truthy(tiny.m >= 1 and tiny.m < 10)
	end)

	t.test("rejects negative, NaN and infinite input", function()
		for _, bad in { -1, 0 / 0, math.huge, -math.huge } do
			expect.throws(function()
				N(bad)
			end)
			expect.throws(function()
				BigNum.new(bad, 0)
			end)
		end
	end)

	t.test("rejects non-integer and unsafe exponents", function()
		for _, bad in { 1.5, 0 / 0, math.huge, 2 ^ 53, -(2 ^ 53) } do
			expect.throws(function()
				BigNum.new(1, bad)
			end)
		end
	end)

	t.test("accepts the exponent limits", function()
		expectParts(BigNum.new(1, MAX), 1, MAX)
		expectParts(BigNum.new(1, -MAX), 1, -MAX)
		expectParts(BigNum.new(10, MAX - 1), 1, MAX)
	end)

	t.test("raises instead of passing the exponent limit", function()
		expect.throws(function()
			BigNum.new(10, MAX)
		end)
		expect.throws(function()
			BigNum.mul(BigNum.new(1, MAX), N(10))
		end)
		expect.throws(function()
			BigNum.add(BigNum.new(9, MAX), BigNum.new(9, MAX))
		end)
		expect.throws(function()
			BigNum.div(BigNum.new(1, -MAX), N(10))
		end)
	end)

	t.test("values are immutable", function()
		local value = N(5)
		expect.throws(function()
			(value :: any).m = 7
		end)
	end)

	-- Comparison

	t.test("orders values across exponents and zero", function()
		local ordered = { BigNum.ZERO, BigNum.new(1, -5), N(0.5), N(1), N(9.5), N(10), BigNum.new(1, 1000) }
		for i, a in ordered do
			for j, b in ordered do
				expect.equal(BigNum.compare(a, b), math.sign(i - j))
			end
		end
	end)

	t.test("comparison helpers agree with compare", function()
		local a, b = N(2), N(3)
		expect.truthy(BigNum.lt(a, b))
		expect.truthy(BigNum.lte(a, a))
		expect.truthy(BigNum.gt(b, a))
		expect.truthy(BigNum.gte(b, b))
		expect.truthy(BigNum.eq(a, N(2)))
		expect.falsy(BigNum.eq(a, b))
	end)

	-- Arithmetic

	t.test("adding one repeatedly stays exact", function()
		local total = BigNum.ZERO
		for i = 1, 100000 do
			if i % 10_000 == 0 then
				task.wait() -- let Studio breathe: long loops without a yield can drop the MCP connection
			end
			total = BigNum.add(total, BigNum.ONE)
			if BigNum.toNumber(total) ~= i then
				error(string.format("drifted at %d: %.17g", i, BigNum.toNumber(total)))
			end
		end
	end)

	t.test("subtracting nearly equal integers is exact", function()
		expectParts(BigNum.sub(N(100000), N(99999)), 1, 0)
		expectParts(BigNum.sub(N(1000000000000), N(999999999999)), 1, 0)
		expectParts(BigNum.sub(N(100), N(99)), 1, 0)
	end)

	t.test("matches exact integer arithmetic on random input", function()
		local random = Random.new(20261130)
		for i = 1, 20000 do
			if i % 10_000 == 0 then
				task.wait() -- let Studio breathe: long loops without a yield can drop the MCP connection
			end
			local x = random:NextInteger(0, 10 ^ random:NextInteger(1, 7))
			local y = random:NextInteger(0, 10 ^ random:NextInteger(1, 7))
			local high, low = math.max(x, y), math.min(x, y)
			local ok = BigNum.eq(BigNum.add(N(x), N(y)), N(x + y))
				and BigNum.eq(BigNum.sub(N(high), N(low)), N(high - low))
				and BigNum.eq(BigNum.mul(N(x), N(y)), N(x * y))
				and BigNum.compare(N(x), N(y)) == math.sign(x - y)
			if not ok then
				error(string.format("mismatch for %d and %d", x, y))
			end
		end
	end)

	t.test("every result is canonical on random wide-range input", function()
		local random = Random.new(7)
		local function sample()
			return BigNum.new(random:NextNumber(0, 1000), random:NextInteger(-40, 40))
		end
		local function check(value)
			if value.m == 0 then
				expectParts(value, 0, 0)
			else
				expect.truthy(value.m >= 1 and value.m < 10 and value.e % 1 == 0)
				expect.truthy(BigNum.eq(value, BigNum.deserialize(BigNum.serialize(value))))
			end
		end
		for _ = 1, 5000 do
			local a, b = sample(), sample()
			check(BigNum.add(a, b))
			check(BigNum.subOrZero(a, b))
			check(BigNum.mul(a, b))
			if not BigNum.isZero(b) then
				check(BigNum.div(a, b))
			end
		end
	end)

	t.test("addition with zero is the identity", function()
		local value = BigNum.new(3.5, 80)
		expect.truthy(BigNum.eq(BigNum.add(value, BigNum.ZERO), value))
		expect.truthy(BigNum.eq(BigNum.add(BigNum.ZERO, value), value))
	end)

	t.test("addition aligns exponents in both orders", function()
		expectParts(BigNum.add(N(1500), N(25)), 1.525, 3)
		expectParts(BigNum.add(N(25), N(1500)), 1.525, 3)
		expectParts(BigNum.add(N(9), N(1)), 1, 1)
		expectClose(BigNum.add(N(0.25), N(0.5)), 7.5, -1)
	end)

	t.test("a term below the precision does not change the result", function()
		local big = BigNum.new(1, 30)
		expect.truthy(BigNum.eq(BigNum.add(big, BigNum.ONE), big))
		expect.truthy(BigNum.eq(BigNum.sub(big, BigNum.ONE), big))
	end)

	t.test("adds beyond the number range", function()
		expectParts(BigNum.add(BigNum.new(5, 1000), BigNum.new(7, 1000)), 1.2, 1001)
	end)

	t.test("sub of equal values is canonical zero", function()
		expectParts(BigNum.sub(BigNum.new(4.2, 99), BigNum.new(4.2, 99)), 0, 0)
	end)

	t.test("sub raises on a negative result", function()
		expect.throws(function()
			BigNum.sub(N(1), N(2))
		end)
		expect.throws(function()
			BigNum.sub(BigNum.ZERO, N(1))
		end)
	end)

	t.test("subOrZero clamps at zero", function()
		expectParts(BigNum.subOrZero(N(1), N(2)), 0, 0)
		expectParts(BigNum.subOrZero(N(5), N(2)), 3, 0)
	end)

	t.test("multiplies and divides beyond the number range", function()
		expectParts(BigNum.mul(BigNum.new(2, 500), BigNum.new(6, 700)), 1.2, 1201)
		expectParts(BigNum.div(BigNum.new(1.2, 1201), BigNum.new(6, 700)), 2, 500)
	end)

	t.test("handles zero in multiplication and division", function()
		expectParts(BigNum.mul(N(5), BigNum.ZERO), 0, 0)
		expectParts(BigNum.div(BigNum.ZERO, N(5)), 0, 0)
		expect.throws(function()
			BigNum.div(N(5), BigNum.ZERO)
		end)
		expect.throws(function()
			BigNum.div(BigNum.ZERO, BigNum.ZERO)
		end)
	end)

	t.test("supports fractional results", function()
		expectParts(BigNum.div(N(1), N(8)), 1.25, -1)
		expectClose(BigNum.mul(N(1.2), N(10)), 1.2, 1)
	end)

	-- Powers and logarithms

	t.test("raises to integer powers", function()
		expectParts(BigNum.pow(N(2), 10), 1.024, 3)
		expectParts(BigNum.pow(N(10), 15), 1, 15)
		expectParts(BigNum.pow(N(1000), -1), 1, -3)
	end)

	t.test("raises to fractional powers", function()
		expectClose(BigNum.pow(N(144), 0.5), 1.2, 1)
		expectClose(BigNum.pow(BigNum.new(1, 101), 0.5), 3.16227766016838, 50)
	end)

	t.test("raises beyond the number range", function()
		expectParts(BigNum.pow(BigNum.new(1, 200), 5), 1, 1000)
		local value = BigNum.pow(N(2), 10000)
		expect.equal(value.e, 3010)
		expect.near(value.m, 1.99506311688, 1e-8)
		local steep = BigNum.pow(N(9), 1000)
		expect.equal(steep.e, 954)
		expect.near(steep.m, 1.7478712517, 1e-8)
	end)

	t.test("supports an exponent only slightly above one", function()
		local result = BigNum.toNumber(BigNum.pow(N(101), 1.0000001))
		expect.near(result, 101.0000466127, 1e-8)
	end)

	t.test("defines the zero cases of pow", function()
		expectParts(BigNum.pow(BigNum.ZERO, 0), 1, 0)
		expectParts(BigNum.pow(BigNum.ZERO, 2), 0, 0)
		expectParts(BigNum.pow(N(7), 0), 1, 0)
		expect.throws(function()
			BigNum.pow(BigNum.ZERO, -1)
		end)
	end)

	t.test("pow rejects invalid powers and overflow", function()
		expect.throws(function()
			BigNum.pow(N(2), 0 / 0)
		end)
		expect.throws(function()
			BigNum.pow(N(2), math.huge)
		end)
		expect.throws(function()
			BigNum.pow(BigNum.new(1, 1e10), 1e10)
		end)
	end)

	t.test("log10 works beyond the number range", function()
		expect.near(BigNum.log10(N(1000)), 3, 1e-12)
		expect.near(BigNum.log10(BigNum.new(2, 5000)), 5000.30102999566, 1e-8)
		expect.throws(function()
			BigNum.log10(BigNum.ZERO)
		end)
	end)

	-- Conversion and persistence

	t.test("toNumber saturates outside the number range", function()
		expect.equal(BigNum.toNumber(BigNum.new(1, 400)), math.huge)
		expect.equal(BigNum.toNumber(BigNum.new(1, -400)), 0)
		expect.equal(BigNum.toNumber(BigNum.ZERO), 0)
		expect.near(BigNum.toNumber(BigNum.new(2, -300)) / 1e-300, 2, 1e-12)
		-- Roblox flushes subnormals to zero, so the contract cuts off before them.
		expect.equal(BigNum.toNumber(BigNum.new(1, -310)), 0)
	end)

	t.test("never rounds a value just below a power of ten upwards", function()
		for digits = 1, 15 do
			local value = 10 ^ digits - 1
			expect.equal(BigNum.toNumber(N(value)), value)
			expect.truthy(BigNum.lt(N(value), N(10 ^ digits)))
		end
	end)

	t.test("converts random integers back exactly", function()
		local random = Random.new(99)
		for i = 1, 20000 do
			if i % 10_000 == 0 then
				task.wait() -- let Studio breathe: long loops without a yield can drop the MCP connection
			end
			local value = math.floor(random:NextNumber() * 10 ^ random:NextInteger(0, 15))
			local result = BigNum.toNumber(N(value))
			if result ~= value then
				error(string.format("%.17g became %.17g", value, result))
			end
		end
	end)

	t.test("serializes to a stable text form", function()
		expect.equal(BigNum.serialize(BigNum.ZERO), "0e0")
		expect.equal(BigNum.serialize(N(2400000)), "2.4e6")
		expect.equal(BigNum.serialize(N(0.005)), "5e-3")
		expect.equal(BigNum.serialize(BigNum.new(1, MAX)), "1e9007199254740991")
	end)

	t.test("deserialize restores exactly what was serialized", function()
		local values = {
			BigNum.ZERO,
			N(1),
			N(999999999999999),
			BigNum.div(N(1), N(3)),
			BigNum.new(9.99999999999999, MAX),
			BigNum.new(1.23456789012345, -MAX),
		}
		for _, value in values do
			local restored = BigNum.deserialize(BigNum.serialize(value))
			expect.truthy(restored ~= nil)
			expectParts(restored, value.m, value.e)
		end
	end)

	t.test("deserialize returns nil for invalid data", function()
		local invalid = {
			"",
			"abc",
			"1",
			"e5",
			"-1e0",
			"10e0",
			"0.5e0",
			"0e5",
			"1e1.5",
			"1e9007199254740992",
			"1..2e0",
			"nane0",
			"infe0",
			"0x1e0",
			" 1e0",
			"1e0 ",
			"1.234567890123456789e0",
			string.rep("1", 100) .. "e0",
		}
		for _, text in invalid do
			if BigNum.deserialize(text) ~= nil then
				error("accepted " .. string.format("%q", text))
			end
		end
		expect.equal(BigNum.deserialize(nil), nil)
		expect.equal(BigNum.deserialize(5), nil)
		expect.equal(BigNum.deserialize({ m = 1, e = 0 }), nil)
	end)
end
