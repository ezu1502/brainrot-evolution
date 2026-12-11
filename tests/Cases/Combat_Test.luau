-- Tests for the strike rules (Shared.rules.Combat) and the player's health
-- (Shared.rules.Health).
return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Combat = require(shared.rules.Combat)
	local Health = require(shared.rules.Health)
	local expect = t.expect

	local N = BigNum.fromNumber
	local combat = Combat.default
	local health = Health.default

	local function expectBig(actual, expected)
		if not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	-- Strikes -----------------------------------------------------------------

	t.test("the numbers are the approved ones", function()
		expect.equal(Balance.combat.lightCooldown, 0.7)
		expect.equal(Balance.combat.heavy.cooldownFactor, 3)
		expect.equal(Balance.combat.heavy.damageFactor, 3.2)
		expect.equal(Balance.combat.damageMultiplier, 1)
		expect.near(combat.cooldownOf("light"), 0.7, 1e-12)
		expect.near(combat.cooldownOf("heavy"), 2.1, 1e-12)
	end)

	t.test("the heavy cooldown follows a faster light one", function()
		expect.near(combat.cooldownOf("light", 0.2), 0.2, 1e-12)
		expect.near(combat.cooldownOf("heavy", 0.2), 0.6, 1e-12)
	end)

	t.test("damage is Power x multiplier, the heavy x3.2, with no minimum", function()
		expectBig(combat.damageOf(N(820), "light"), N(820))
		expectBig(combat.damageOf(N(820), "heavy"), N(2624))
		expectBig(combat.damageOf(N(820), "light", 2), N(1640))
		expect.truthy(BigNum.isZero(combat.damageOf(BigNum.ZERO, "heavy")))
		local huge = BigNum.new(3, 500)
		expectBig(combat.damageOf(huge, "heavy"), BigNum.mul(huge, N(3.2)))
	end)

	t.test("the first strike of each kind is always allowed", function()
		local timer = combat.newTimer()
		expect.truthy(combat.canStrike(timer, "light", 0))
		expect.truthy(combat.canStrike(timer, "heavy", 0))
	end)

	t.test("a strike waits for its own cooldown and is not queued", function()
		local timer = combat.afterStrike(combat.newTimer(), "light", 10)
		expect.falsy(combat.canStrike(timer, "light", 10.5))
		expect.falsy(combat.canStrike(timer, "light", 10.69))
		expect.truthy(combat.canStrike(timer, "light", 10.7))
		timer = combat.afterStrike(combat.newTimer(), "heavy", 10)
		expect.falsy(combat.canStrike(timer, "heavy", 12))
		expect.truthy(combat.canStrike(timer, "heavy", 12.1))
	end)

	t.test("light and heavy have separate cooldowns but never land together", function()
		local gap = Balance.combat.minGap
		local timer = combat.afterStrike(combat.newTimer(), "light", 10)
		expect.falsy(combat.canStrike(timer, "heavy", 10))
		expect.falsy(combat.canStrike(timer, "heavy", 10 + gap / 2))
		expect.truthy(combat.canStrike(timer, "heavy", 10 + gap))
		-- After a heavy one, a light one only waits the gap, not 2.1 s.
		timer = combat.afterStrike(timer, "heavy", 11)
		expect.falsy(combat.canStrike(timer, "light", 11 + gap / 2))
		expect.truthy(combat.canStrike(timer, "light", 11 + gap))
		expect.falsy(combat.canStrike(timer, "heavy", 12))
	end)

	t.test("the gap does not slow down strikes of the same kind", function()
		local rules = Combat.new({
			lightCooldown = 0.1,
			heavy = { cooldownFactor = 3, damageFactor = 3.2 },
			minGap = 0.25,
			radius = 10,
			damageMultiplier = 1,
		})
		local timer = rules.afterStrike(rules.newTimer(), "light", 0)
		expect.truthy(rules.canStrike(timer, "light", 0.1))
	end)

	t.test("readyAt is the first moment a strike is allowed", function()
		local timer = combat.newTimer()
		expect.equal(combat.readyAt(timer, "light"), -math.huge)
		timer = combat.afterStrike(timer, "light", 10)
		expect.near(combat.readyAt(timer, "light"), 10.7, 1e-9)
		expect.near(combat.readyAt(timer, "heavy"), 10 + Balance.combat.minGap, 1e-9)
		timer = combat.afterStrike(timer, "heavy", 11)
		expect.near(combat.readyAt(timer, "heavy"), 13.1, 1e-9)
		expect.near(combat.readyAt(timer, "light"), 11 + Balance.combat.minGap, 1e-9)
	end)

	t.test("the timer is never changed in place", function()
		local first = combat.newTimer()
		local second = combat.afterStrike(first, "light", 5)
		expect.equal(first.light, nil)
		expect.equal(second.light, 5)
		expect.truthy(table.isfrozen(second))
	end)

	t.test("a strike reaches everything inside its radius, in every direction", function()
		local center = Vector3.new(10, 3, -4)
		local radius = combat.radius
		expect.equal(radius, Balance.combat.radius)
		expect.truthy(combat.reaches(center, center))
		expect.truthy(combat.reaches(center, center + Vector3.new(radius, 0, 0)))
		expect.truthy(combat.reaches(center, center + Vector3.new(0, 0, -radius)))
		expect.falsy(combat.reaches(center, center + Vector3.new(radius + 0.01, 0, 0)))
		expect.truthy(combat.reaches(center, center + Vector3.new(15, 0, 0), 20))
	end)

	t.test("an unknown strike kind is a bug", function()
		expect.throws(function()
			combat.cooldownOf("kick" :: any)
		end)
		expect.throws(function()
			combat.damageOf(N(1), "kick" :: any)
		end)
	end)

	t.test("refuses a combat config with a typo", function()
		local function config(changes)
			local base = {
				lightCooldown = 0.7,
				heavy = { cooldownFactor = 3, damageFactor = 3.2 },
				minGap = 0.25,
				radius = 10,
				damageMultiplier = 1,
			}
			for key, value in changes do
				base[key] = value
			end
			return base
		end
		for _, bad in {
			config({ lightCooldown = 0 }),
			config({ lightCooldown = math.huge }),
			config({ heavy = { cooldownFactor = 0.5, damageFactor = 3.2 } }),
			config({ heavy = { cooldownFactor = 3, damageFactor = 0 } }),
			config({ minGap = -1 }),
			config({ radius = 0 }),
			config({ damageMultiplier = 0 }),
		} do
			expect.truthy(Combat.validate(bad) ~= nil)
			expect.throws(function()
				Combat.new(bad)
			end)
		end
		expect.equal(Combat.validate(Balance.combat), nil)
	end)

	-- Health ------------------------------------------------------------------

	t.test("max health is 0.7 x Power, never below 50", function()
		expectBig(health.maxOf(N(100)), N(70))
		expectBig(health.maxOf(N(820)), N(574))
		expectBig(health.maxOf(BigNum.ZERO), N(50))
		expectBig(health.maxOf(N(71)), N(50)) -- 49.7 -> 50
		local huge = BigNum.new(2, 900)
		expectBig(health.maxOf(huge), BigNum.mul(huge, N(0.7)))
	end)

	t.test("recovers 15% of the max per second with no strike", function()
		local max = N(1000)
		expectBig(health.regenerate(N(100), max, 1, nil), N(250))
		expectBig(health.regenerate(N(100), max, 2, 10), N(400))
	end)

	t.test("recovery starts 1.5 s after the last strike", function()
		local max = N(1000)
		expectBig(health.regenerate(N(100), max, 1, 1), N(100))
		expectBig(health.regenerate(N(100), max, 0.5, 1.5), N(100))
		-- The tick ended 2.5 s after the strike: only the last 1 s heals.
		expectBig(health.regenerate(N(100), max, 2, 2.5), N(250))
	end)

	t.test("recovery never goes above the max", function()
		local max = N(1000)
		expectBig(health.regenerate(N(990), max, 1, nil), max)
		expectBig(health.regenerate(max, max, 1, nil), max)
		expectBig(health.regenerate(N(2000), max, 0, nil), max)
	end)

	t.test("refuses a health config with a typo", function()
		for _, bad in {
			{ perPower = 0, minimum = 50, regenPerSecond = 0.15, regenDelay = 1.5 },
			{ perPower = 0.7, minimum = 0, regenPerSecond = 0.15, regenDelay = 1.5 },
			{ perPower = 0.7, minimum = 50, regenPerSecond = -1, regenDelay = 1.5 },
			{ perPower = 0.7, minimum = 50, regenPerSecond = 0.15, regenDelay = -1 },
		} do
			expect.truthy(Health.validate(bad) ~= nil)
			expect.throws(function()
				Health.new(bad)
			end)
		end
		expect.equal(Health.validate(Balance.health), nil)
	end)
end
