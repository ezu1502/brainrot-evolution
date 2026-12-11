-- Tests for the Upgrades bought with Trophies (Shared.rules.Upgrades) and
-- their levels in the player data (Shared.rules.Stats).
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Upgrades = require(shared.rules.Upgrades)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local rules = Upgrades.default
	local N = BigNum.fromNumber

	local function expectBig(actual, expected)
		if not actual or not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {actual and BigNum.serialize(actual) or "nil"}`, 2)
		end
	end

	-- The numbers live only in Balance and may change any time: these tests
	-- read them from there and check the rules, never today's values.
	local ROWS = {}
	for _, row in Balance.upgrades do
		ROWS[row.id] = row
	end

	local function rounded(value)
		return math.round(value * 1e6) / 1e6
	end

	t.test("the list follows Balance, in its order, and is valid", function()
		local expected = {}
		for _, row in Balance.upgrades do
			table.insert(expected, row.id)
		end
		expect.equal(table.concat(rules.ids(), ","), table.concat(expected, ","))
		expect.equal(Upgrades.validate(Balance.upgrades), nil)
		-- The Upgrades the game uses must exist (Phase 5 decision).
		for _, id in { "damage", "attackSpeed", "maxHealth", "moveSpeed", "trophyBonus", "globalMultiplier" } do
			expect.truthy(rules.has(id))
		end
	end)

	t.test("every level's value follows its kind of effect", function()
		for id, row in ROWS do
			local effect = row.effect
			for _, level in { 0, 1, 3, row.maxLevel } do
				local value = rules.valueAt(id, level)
				if effect.kind == "add" then
					expect.equal(value, rounded(effect.base + effect.step * level))
				elseif effect.kind == "subtract" then
					expect.equal(value, math.max(effect.floor, rounded(effect.base - effect.step * level)))
				else
					expect.near(value, effect.base * effect.factor ^ level, 1e-9 * value)
				end
			end
			expect.equal(rules.valueAt(id, 0), effect.base)
		end
	end)

	t.test("added values read clean (1.3, not 1.3000000000000003)", function()
		local custom = Upgrades.new({
			{ id = "x", effect = { kind = "add", base = 1, step = 0.1 }, maxLevel = 5, cost = { first = 10, growth = 1.5 } },
		})
		expect.equal(custom.valueAt("x", 3), 1.3)
	end)

	t.test("each level costs more, in whole Trophies; the last has no price", function()
		for id, row in ROWS do
			local previous = nil
			for level = 0, math.min(row.maxLevel - 1, 8) do
				local cost = rules.costOf(id, level) :: any
				local exact = row.cost.first * row.cost.growth ^ level
				expect.truthy(BigNum.eq(cost, N(math.floor(exact + 0.5 + 1e-9 * exact))))
				if previous and row.cost.growth > 1 then
					expect.truthy(BigNum.gte(cost, previous))
				end
				previous = cost
			end
			expect.equal(rules.costOf(id, row.maxLevel), nil)
		end
	end)

	t.test("an unknown Upgrade or a level out of range is a bug", function()
		expect.falsy(rules.has("jetpack"))
		expect.throws(function()
			rules.valueAt("jetpack", 0)
		end)
		expect.throws(function()
			rules.valueAt("damage", -1)
		end)
		expect.throws(function()
			rules.costOf("damage", 1.5)
		end)
		expect.throws(function()
			rules.valueAt("damage", rules.maxLevel("damage") + 1)
		end)
	end)

	t.test("adding or removing an Upgrade is just a row", function()
		local rows = {
			{ id = "jump", effect = { kind = "add", base = 50, step = 5 }, maxLevel = 4, cost = { first = 10, growth = 2 } },
		}
		local custom = Upgrades.new(rows)
		expect.equal(table.concat(custom.ids(), ","), "jump")
		expect.equal(custom.valueAt("jump", 4), 70)
		expectBig(custom.costOf("jump", 3), N(80))
	end)

	t.test("refuses rows with a typo", function()
		local function row(change)
			local r = { id = "x", effect = { kind = "add", base = 1, step = 0.1 }, maxLevel = 5, cost = { first = 10, growth = 1.5 } }
			change(r)
			return { r }
		end
		for _, change in {
			function(r) r.id = "" end,
			function(r) r.effect.kind = "teleport" end,
			function(r) r.effect.step = 0 end,
			function(r) r.effect = { kind = "subtract", base = 1, step = 0.1, floor = 2 } end,
			function(r) r.effect = { kind = "multiply", base = 1, factor = 1 } end,
			function(r) r.maxLevel = 0 end,
			function(r) r.cost.first = 0 end,
			function(r) r.cost.growth = 0.5 end,
		} do
			expect.truthy(Upgrades.validate(row(change)) ~= nil)
		end
		local twice = row(function() end)
		table.insert(twice, twice[1])
		expect.truthy(Upgrades.validate(twice) ~= nil)
	end)

	-- Player data ---------------------------------------------------------------

	t.test("a new profile has no Upgrade; levels are stored and stay valid", function()
		local data = Schema.default(1)
		expect.equal(Stats.upgradeLevelOf(data, "damage"), 0)
		expect.equal(Stats.upgradeValue(data, "damage"), rules.valueAt("damage", 0))
		Stats.setUpgradeLevel(data, "damage", 3)
		expect.equal(Stats.upgradeLevelOf(data, "damage"), 3)
		expect.equal(Stats.upgradeValue(data, "damage"), rules.valueAt("damage", 3))
		expect.equal(Schema.validate(data), nil)
	end)

	t.test("a level above a lowered maximum counts as the maximum", function()
		local data = Schema.default(1)
		Stats.setUpgradeLevel(data, "moveSpeed", 99)
		expect.equal(Stats.upgradeLevelOf(data, "moveSpeed"), rules.maxLevel("moveSpeed"))
	end)

	t.test("Upgrades survive a Rebirth: they are saved apart from the Power", function()
		local data = Schema.default(1)
		Stats.setUpgradeLevel(data, "trophyBonus", 2)
		Stats.setPower(data, BigNum.ZERO)
		Stats.setRebirths(data, Stats.rebirthsOf(data) + 1)
		expect.equal(Stats.upgradeLevelOf(data, "trophyBonus"), 2)
	end)
	-- What the Upgrades change --------------------------------------------------

	t.test("Attack Speed at level 0 is the game's own wait", function()
		expect.equal(rules.valueAt("attackSpeed", 0), Balance.combat.lightCooldown)
	end)

	t.test("the Global Multiplier multiplies every click", function()
		local data = Schema.default(1)
		local before = Stats.clickGain(data)
		Stats.setUpgradeLevel(data, "globalMultiplier", 2)
		local factor = rules.valueAt("globalMultiplier", 2)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(before, N(factor))))
		expect.truthy(BigNum.eq(Stats.clickGain(data, 1), BigNum.mul(Stats.clickGain(Schema.default(1), 1), N(factor))))
	end)

	t.test("each effect reads its Upgrade", function()
		local data = Schema.default(1)
		for id, level in { damage = 2, maxHealth = 4, attackSpeed = 3, moveSpeed = 5, trophyBonus = 1 } do
			Stats.setUpgradeLevel(data, id, level)
		end
		expect.equal(Stats.damageFactorOf(data), rules.valueAt("damage", 2))
		expect.equal(Stats.healthFactorOf(data), rules.valueAt("maxHealth", 4))
		expect.equal(Stats.lightCooldownOf(data), rules.valueAt("attackSpeed", 3))
		expect.equal(Stats.walkSpeedOf(data), rules.valueAt("moveSpeed", 5))
		expectBig(Stats.trophyRewardOf(data, N(100)), Stats.withTrophyBonus(N(100), rules.valueAt("trophyBonus", 1)))
	end)

	t.test("a Trophy Bonus reward is whole below 1e15, exact above", function()
		expectBig(Stats.withTrophyBonus(N(10), 1.3), N(13))
		expectBig(Stats.withTrophyBonus(N(113), 1.1), N(124)) -- 124.3
		expectBig(Stats.withTrophyBonus(N(5), 1.1), N(6)) -- 5.5 up
		expectBig(Stats.withTrophyBonus(BigNum.new(2, 30), 1.5), BigNum.new(3, 30))
		expectBig(Stats.withTrophyBonus(N(10), 1), N(10))
	end)
end
