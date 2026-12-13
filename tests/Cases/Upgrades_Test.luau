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

	-- What Stage `stage`'s Return Pad pays (may be fractional), whole.
	local function reward(stage, trophies)
		local config = trophies or Balance.stages.trophies
		local exact = config.first * config.growth ^ (stage - 1)
		return N(math.max(1, math.floor(exact + 0.5 + 1e-9 * exact)))
	end

	local function row(id, levels, kind, from, to, points)
		local price = {}
		for _, point in points do
			table.insert(price, { at = point[1], stage = point[2] })
		end
		return { id = id, levels = levels, effect = { kind = kind, from = from, to = to }, price = price }
	end

	t.test("the list follows Balance, in its order, and is valid", function()
		local expected = {}
		for _, entry in Balance.upgrades do
			table.insert(expected, entry.id)
		end
		expect.equal(table.concat(rules.ids(), ","), table.concat(expected, ","))
		expect.equal(Upgrades.validate(Balance.upgrades), nil)
		-- The Upgrades the game uses must exist (Phase 5 decision).
		for _, id in { "damage", "attackSpeed", "maxHealth", "moveSpeed", "trophyBonus", "globalMultiplier", "petSlots", "petLuck", "titleLuck" } do
			expect.truthy(rules.has(id))
		end
	end)

	t.test("every Upgrade goes from `from` to `to` in its levels, evenly", function()
		for id, entry in ROWS do
			local effect = entry.effect
			expect.equal(rules.maxLevel(id), entry.levels)
			expect.equal(rules.valueAt(id, 0), effect.from)
			expect.near(rules.valueAt(id, entry.levels), effect.to, 1e-9 * math.abs(effect.to))
			local previous = rules.valueAt(id, 0)
			for level = 1, entry.levels do
				local value = rules.valueAt(id, level)
				local share = level / entry.levels
				local exact = if effect.kind == "multiply"
					then effect.from * (effect.to / effect.from) ^ share
					else effect.from + (effect.to - effect.from) * share
				expect.near(value, exact, 1e-9 * math.abs(exact))
				-- Always moving the same way.
				expect.truthy((value - previous) * (effect.to - effect.from) > 0)
				previous = value
			end
		end
	end)

	t.test("values read clean (1.3, not 1.3000000000000003; 2, not 1.9999)", function()
		local custom = Upgrades.new({
			row("x", 10, "add", 1, 2, { { 1, 1 }, { 2, 5 } }),
			row("y", 40, "multiply", 1, 2 ^ 40, { { 1, 1 }, { 2 ^ 40, 5 } }),
		})
		expect.equal(custom.valueAt("x", 3), 1.3)
		expect.equal(custom.valueAt("y", 1), 2)
		expect.equal(custom.valueAt("y", 10), 1024)
		expect.equal(custom.valueAt("y", 40), 2 ^ 40)
	end)

	t.test("prices: whole Trophies, never cheaper, the top costs its last Stage", function()
		for id, entry in ROWS do
			local previous = nil
			for level = 0, entry.levels - 1 do
				local cost = rules.costOf(id, level) :: any
				local plain = BigNum.toNumber(cost)
				if plain < 1e15 then
					expect.equal(plain % 1, 0)
				end
				if previous then
					expect.truthy(BigNum.gte(cost, previous))
				end
				previous = cost
			end
			local last = entry.price[#entry.price]
			expect.truthy(BigNum.eq(rules.costOf(id, entry.levels - 1) :: any, reward(last.stage)))
			expect.equal(rules.costOf(id, entry.levels), nil)
			-- Every point in between: the level reaching it costs its Stage.
			for _, point in entry.price do
				for level = 1, entry.levels do
					if rules.valueAt(id, level) == point.at then
						expect.truthy(BigNum.eq(rules.costOf(id, level - 1) :: any, reward(point.stage)))
					end
				end
			end
		end
	end)

	t.test("a middle price point bends the curve", function()
		local trophies = { first = 10, growth = 2 }
		local custom = Upgrades.new({ row("x", 10, "add", 0, 10, { { 0, 1 }, { 5, 2 }, { 10, 10 } }) }, trophies)
		expect.truthy(BigNum.eq(custom.costOf("x", 4) :: any, reward(2, trophies))) -- reaching 5
		expect.truthy(BigNum.eq(custom.costOf("x", 5) :: any, reward(2 + 8 / 5, trophies))) -- reaching 6
		expect.truthy(BigNum.eq(custom.costOf("x", 9) :: any, reward(10, trophies))) -- reaching 10
	end)

	t.test("changing only the number of levels keeps the range and the top price", function()
		local few = Upgrades.new({ row("x", 10, "add", 1, 11, { { 1, 2 }, { 11, 35 } }) })
		local many = Upgrades.new({ row("x", 100, "add", 1, 11, { { 1, 2 }, { 11, 35 } }) })
		expect.equal(few.valueAt("x", 10), many.valueAt("x", 100))
		expect.truthy(BigNum.eq(few.costOf("x", 9) :: any, many.costOf("x", 99) :: any))
		expect.equal(many.valueAt("x", 1), 1.1)
		expect.equal(few.valueAt("x", 1), 2)
	end)

	t.test("a value that goes down (a wait) works the same", function()
		local custom = Upgrades.new({ row("wait", 45, "add", 0.7, 0.25, { { 0.7, 3 }, { 0.25, 20 } }) })
		expect.equal(custom.valueAt("wait", 5), 0.65)
		expect.equal(custom.valueAt("wait", 45), 0.25)
		expect.truthy(BigNum.eq(custom.costOf("wait", 44) :: any, reward(20)))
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
		local custom = Upgrades.new({ row("jump", 4, "add", 50, 70, { { 50, 1 }, { 70, 3 } }) })
		expect.equal(table.concat(custom.ids(), ","), "jump")
		expect.equal(custom.valueAt("jump", 4), 70)
		expect.truthy(BigNum.eq(custom.costOf("jump", 3) :: any, reward(3)))
	end)

	t.test("refuses rows with a typo", function()
		local function broken(change)
			local r = row("x", 5, "add", 1, 2, { { 1, 1 }, { 2, 5 } })
			change(r)
			return { r }
		end
		for _, change in {
			function(r) r.id = "" end,
			function(r) r.levels = 0 end,
			function(r) r.levels = 2.5 end,
			function(r) r.effect.kind = "teleport" end,
			function(r) r.effect.to = 1 end,
			function(r) r.effect = { kind = "multiply", from = 0, to = 4 } end,
			function(r) r.price = { { at = 1, stage = 1 } } end,
			function(r) r.price[1].at = 1.5 end, -- does not start at `from`
			function(r) r.price[2].at = 3 end, -- does not end at `to`
			function(r) r.price[1].stage = 0 end,
			function(r) r.price[2].stage = 0.5 end,
			function(r) table.insert(r.price, 2, { at = 0.5, stage = 2 }) end, -- out of order
			function(r) table.insert(r.price, 2, { at = 1.5, stage = 9 }) end, -- a later Stage cheaper
		} do
			expect.truthy(Upgrades.validate(broken(change)) ~= nil)
		end
		local twice = broken(function() end)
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

	t.test("Equipped Pet Slots go from 1 to 5, whole at every level (Phase 7)", function()
		local data = Schema.default(1)
		expect.equal(Stats.petSlotsOf(data), 1)
		for level = 1, rules.maxLevel("petSlots") do
			Stats.setUpgradeLevel(data, "petSlots", level)
			local slots = Stats.petSlotsOf(data)
			expect.equal(slots % 1, 0)
			expect.equal(slots, 1 + level)
		end
		expect.equal(Stats.petSlotsOf(data), 5)
	end)

	t.test("Pet Luck and Title Luck read their Upgrades; the trail multiplies Title Luck", function()
		local data = Schema.default(1)
		expect.equal(Stats.petLuckOf(data), 1)
		expect.equal(Stats.titleLuckOf(data), 1)
		Stats.setUpgradeLevel(data, "petLuck", 10)
		Stats.setUpgradeLevel(data, "titleLuck", 20)
		expect.equal(Stats.petLuckOf(data), rules.valueAt("petLuck", 10))
		expect.equal(Stats.titleLuckOf(data), rules.valueAt("titleLuck", 20))
		local trail = Balance.trails.list[1]
		Stats.addTrail(data, trail.id)
		Stats.equipTrail(data, trail.id)
		expect.near(Stats.titleLuckOf(data), rules.valueAt("titleLuck", 20) * trail.titleLuck, 1e-9)
		-- Luck changes the chances an egg shows (Secret never).
		local Draw = require(shared.rules.Draw)
		local Pets = require(shared.rules.Pets)
		local entries = Pets.default.eggEntries(Pets.default.eggAt(1) :: string)
		local plain = Draw.chances(entries, 1)
		local lucky = Draw.chances(entries, Stats.petLuckOf(data))
		for index, entry in plain do
			if entry.rarity == "secret" then
				expect.equal(lucky[index].chance, entry.chance)
			elseif entry.rarity ~= "common" then
				expect.truthy(lucky[index].chance > entry.chance)
			end
		end
	end)

	t.test("a Trophy Bonus reward is whole below 1e15, exact above", function()
		expectBig(Stats.withTrophyBonus(N(10), 1.3), N(13))
		expectBig(Stats.withTrophyBonus(N(113), 1.1), N(124)) -- 124.3
		expectBig(Stats.withTrophyBonus(N(5), 1.1), N(6)) -- 5.5 up
		expectBig(Stats.withTrophyBonus(BigNum.new(2, 30), 1.5), BigNum.new(3, 30))
		expectBig(Stats.withTrophyBonus(N(10), 1), N(10))
	end)
end
