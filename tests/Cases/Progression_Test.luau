-- Contract tests for Shared.rules.Progression and Shared.rules.Curves.
-- The same properties are checked for several curve configurations, so a new
-- curve kind or new Balance values are covered without new tests.
return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Curves = require(shared.rules.Curves)
	local Progression = require(shared.rules.Progression)
	local expect = t.expect

	local N = BigNum.fromNumber

	local function expectBig(actual, expected, label)
		if not BigNum.eq(actual, expected) then
			error(string.format("%s: expected %s, got %s", label, BigNum.serialize(expected), BigNum.serialize(actual)), 2)
		end
	end

	-- Different shapes: an earlier candidate of the game's values, another start
	-- Level, slow growth, fast growth (reaches BigNum-only magnitudes) and an
	-- offset start.
	local CONFIGS = {
		{ curve = "exponential", startLevel = 0, base = 75, growth = 1.15 },
		{ curve = "exponential", startLevel = 1, base = 75, growth = 1.15 },
		{ curve = "exponential", startLevel = 0, base = 1, growth = 1.01 },
		{ curve = "exponential", startLevel = 0, base = 1000, growth = 2 },
		{ curve = "exponential", startLevel = 3, base = 10, growth = 1.5 },
	}
	local LEVELS = 150

	local function label(config)
		return string.format("%s(start %d, base %s, growth %s)", config.curve, config.startLevel, tostring(config.base), tostring(config.growth))
	end

	t.test("the game's Balance is a valid curve and is what Progression.default uses", function()
		expect.equal(Progression.validate(Balance.progression), nil)
		expect.equal(Progression.default.startLevel, Balance.progression.startLevel)
		expectBig(Progression.default.requiredFor(5), Progression.new(Balance.progression).requiredFor(5), "default vs Balance")
	end)

	t.test("the approved first version: base 65, +15% per Level, starting at Level 0", function()
		-- These pin the values approved on 2026-12-04. Change them together with Balance.
		local p = Progression.new({ curve = "exponential", startLevel = 0, base = 65, growth = 1.15 })
		local totals = { [0] = 0, [1] = 65, [2] = 140, [3] = 226, [4] = 325, [5] = 439 }
		for level, total in totals do
			expectBig(p.requiredFor(level), N(total), "requiredFor(" .. level .. ")")
		end
		expectBig(p.costOf(0), N(65), "costOf(0)")
		expectBig(p.costOf(1), N(75), "costOf(1)")
		expectBig(p.costOf(4), N(114), "costOf(4)")
		expect.equal(p.levelOf(BigNum.ZERO), 0)
		expect.equal(p.levelOf(N(64)), 0)
		expect.equal(p.levelOf(N(65)), 1)
		expect.equal(p.levelOf(N(438)), 4)
		expect.equal(p.levelOf(N(439)), 5) -- the first Rebirth
	end)

	t.test("the Level is only a reading of the Power: it never spends or changes it", function()
		local p = Progression.default
		-- Whole amounts below 10^15, where BigNum is exact, so the split adds up exactly.
		for _, amount in { 0, 64, 65, 439, 12345, 98765432101 } do
			local power = N(amount)
			local before = BigNum.serialize(power)
			local progress = p.progressOf(power)
			p.levelOf(power)
			p.costOf(progress.level)
			-- The value itself is untouched (BigNum values are frozen) ...
			expect.equal(BigNum.serialize(power), before)
			expect.truthy(table.isfrozen(power))
			-- ... and the bar only splits it for display: the requirement of the
			-- current Level plus the progress shown is the whole Power again.
			expectBig(BigNum.add(p.requiredFor(progress.level), progress.current), power, "split of " .. before)
		end
	end)

	t.test("every configuration: the start Level needs no Power, and 0 Power is the start Level", function()
		for _, config in CONFIGS do
			local p = Progression.new(config)
			expectBig(p.requiredFor(config.startLevel), BigNum.ZERO, label(config))
			expectBig(p.requiredFor(config.startLevel - 1), BigNum.ZERO, label(config) .. " below start")
			expect.equal(p.levelOf(BigNum.ZERO), config.startLevel)
		end
	end)

	t.test("every configuration: totals rise, every Level costs Power, none is skipped", function()
		for _, config in CONFIGS do
			local p = Progression.new(config)
			local previous = p.requiredFor(config.startLevel)
			for level = config.startLevel + 1, config.startLevel + LEVELS do
				local required = p.requiredFor(level)
				if not BigNum.gt(required, previous) then
					error(string.format("%s: requiredFor(%d) does not rise", label(config), level))
				end
				expect.truthy(BigNum.gt(p.costOf(level - 1), BigNum.ZERO))
				expectBig(BigNum.add(previous, p.costOf(level - 1)), required, label(config) .. " cost sum at " .. level)
				previous = required
			end
		end
	end)

	t.test("every configuration: a Level is reached exactly at its requirement", function()
		for _, config in CONFIGS do
			local p = Progression.new(config)
			for level = config.startLevel + 1, config.startLevel + LEVELS do
				local required = p.requiredFor(level)
				if p.levelOf(required) ~= level then
					error(string.format("%s: levelOf(requiredFor(%d)) = %d", label(config), level, p.levelOf(required)))
				end
				-- One Power short stays on the previous Level (while integers are exact).
				if BigNum.lt(required, N(1e15)) then
					expect.equal(p.levelOf(BigNum.sub(required, BigNum.ONE)), level - 1)
				end
			end
		end
	end)

	t.test("every configuration: small totals are whole numbers", function()
		for _, config in CONFIGS do
			local p = Progression.new(config)
			for level = config.startLevel, config.startLevel + LEVELS do
				local required = p.requiredFor(level)
				if BigNum.lt(required, N(1e15)) then
					local value = BigNum.toNumber(required)
					if value % 1 ~= 0 then
						error(string.format("%s: requiredFor(%d) = %s is not whole", label(config), level, tostring(value)))
					end
				end
			end
		end
	end)

	t.test("every configuration: huge Power gets a consistent Level and bar", function()
		local powers = {
			N(1e20), N(1e100), N(1e300),
			BigNum.new(1, 5000), BigNum.new(3.3, 1e6), BigNum.new(9.99, 1e9),
		}
		for _, config in CONFIGS do
			local p = Progression.new(config)
			for _, power in powers do
				local level = p.levelOf(power)
				local where = label(config) .. " at " .. BigNum.serialize(power)
				expect.truthy(level >= config.startLevel)
				if not (BigNum.lte(p.requiredFor(level), power) and BigNum.lt(power, p.requiredFor(level + 1))) then
					error(where .. ": Level " .. level .. " does not contain the Power")
				end
				local progress = p.progressOf(power)
				expect.equal(progress.level, level)
				expect.truthy(progress.fraction >= 0 and progress.fraction < 1)
				expect.truthy(BigNum.lt(progress.current, progress.needed))
			end
		end
	end)

	t.test("every configuration: more Power never means a lower Level", function()
		local random = Random.new(20261204)
		for _, config in CONFIGS do
			local p = Progression.new(config)
			local power, last = BigNum.ZERO, config.startLevel
			for _ = 1, 300 do
				power = BigNum.add(power, BigNum.mul(power, N(random:NextNumber(0, 0.3))))
				power = BigNum.add(power, N(random:NextInteger(1, 50)))
				local level = p.levelOf(power)
				expect.truthy(level >= last)
				last = level
			end
		end
	end)

	t.test("the bar: empty at a requirement, partly filled between two", function()
		local p = Progression.new(CONFIGS[1])
		local atLevel = p.progressOf(N(162)) -- exactly Level 2
		expect.equal(atLevel.level, 2)
		expectBig(atLevel.current, BigNum.ZERO, "current at the requirement")
		expectBig(atLevel.needed, N(99), "needed for Level 3")
		expect.equal(atLevel.fraction, 0)

		local between = p.progressOf(N(200))
		expect.equal(between.level, 2)
		expectBig(between.current, N(38), "current between Levels")
		expect.near(between.fraction, 38 / 99, 1e-9)
	end)

	t.test("rejects invalid configurations with a reason", function()
		local good = { curve = "exponential", startLevel = 0, base = 75, growth = 1.15 }
		local function with(key, value)
			local config = table.clone(good)
			config[key] = value
			return config
		end
		local bad = {
			with("curve", "spiral"),
			with("curve", nil),
			with("base", 0.5),
			with("base", 0 / 0),
			with("growth", 1),
			with("growth", 0.9),
			with("growth", math.huge),
			with("startLevel", -1),
			with("startLevel", 1.5),
			with("startLevel", "0"),
		}
		for _, config in bad do
			expect.truthy(type(Progression.validate(config)) == "string")
			expect.throws(function()
				Progression.new(config)
			end)
		end
		expect.truthy(type(Progression.validate(nil)) == "string")
		expect.equal(Progression.validate(good), nil)
	end)

	t.test("lists the available curve kinds", function()
		expect.truthy(table.find(Curves.kinds(), "exponential") ~= nil)
	end)
end
