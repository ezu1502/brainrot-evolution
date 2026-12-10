-- Tests for the Stage rules (Shared.rules.Stages) and the Trophies and Stage
-- progress kept in the player data (Shared.rules.Stats).
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Health = require(shared.rules.Health)
	local Combat = require(shared.rules.Combat)
	local Stages = require(shared.rules.Stages)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local stages = Stages.default

	local function expectBig(actual, expected)
		if not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	local function expectClose(actual, expected)
		local ratio = BigNum.toNumber(BigNum.div(actual, expected))
		if math.abs(ratio - 1) > 1e-9 then
			error(`expected about {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	t.test("recommended Power: 100 in Stage 1, x2.5 per Stage", function()
		expectBig(stages.recommendedPower(1), N(100))
		expectBig(stages.recommendedPower(2), N(250))
		expectBig(stages.recommendedPower(3), N(625))
		expectClose(stages.recommendedPower(10), N(100 * 2.5 ^ 9))
		expectClose(stages.recommendedPower(35), N(100 * 2.5 ^ 34))
		expectClose(stages.recommendedPower(1000), BigNum.mul(N(100), BigNum.pow(N(2.5), 999)))
	end)

	t.test("Trophies: 10 in Stage 1, x1.6 per Stage, whole numbers", function()
		local expected = { 10, 16, 26, 41, 66, 105 }
		for stage, trophies in expected do
			expectBig(stages.trophiesOf(stage), N(trophies))
		end
		expectBig(stages.trophiesOf(35), N(math.floor(10 * 1.6 ^ 34 + 0.5)))
	end)

	t.test("a Return Pad pays its own Stage's Trophies times its multiplier", function()
		expectBig(stages.rewardOf(3, 1), N(26))
		expectBig(stages.rewardOf(3, 2), N(52))
		expectBig(stages.rewardOf(3, 10), N(260))
		expectBig(stages.rewardOf(1, 1), N(10))
		expect.throws(function()
			stages.rewardOf(3, 0)
		end)
	end)

	t.test("with the recommended Power an enemy takes 5 light strikes", function()
		for _, stage in { 1, 3, 10, 35, 200 } do
			local power = stages.recommendedPower(stage)
			local strike = Combat.default.damageOf(power, "light")
			expectClose(stages.enemyHealth(stage), BigNum.mul(strike, N(5)))
		end
	end)

	t.test("with the recommended Power the player takes 10 enemy hits", function()
		-- Stage 1: 100 Power -> 70 health -> 7 per hit.
		expectBig(stages.enemyDamage(1), N(7))
		for _, stage in { 2, 10, 35 } do
			local maxHealth = Health.default.maxOf(stages.recommendedPower(stage))
			expectClose(BigNum.mul(stages.enemyDamage(stage), N(10)), maxHealth)
		end
	end)

	t.test("a horde has 5 to 8 enemies", function()
		local random = Random.new(7)
		local seen = {}
		for _ = 1, 400 do
			local size = stages.hordeSize(random)
			expect.truthy(size >= 5 and size <= 8 and size % 1 == 0)
			seen[size] = true
		end
		for size = 5, 8 do
			expect.truthy(seen[size])
		end
	end)

	t.test("about 30% of the enemies are shooters", function()
		local random = Random.new(11)
		local shooters = 0
		for _ = 1, 2000 do
			if stages.enemyKind(random) == "shooter" then
				shooters += 1
			end
		end
		expect.truthy(shooters > 500 and shooters < 700)
	end)

	t.test("bosses in 10, 20 and 30 with a horde, 35 alone", function()
		for _, stage in { 10, 20, 30 } do
			local boss = stages.bossOf(stage)
			expect.truthy(boss ~= nil and boss.horde == true)
		end
		local last = stages.bossOf(35)
		expect.truthy(last ~= nil and last.horde == false)
		for _, stage in { 1, 9, 11, 34, 36, 40 } do
			expect.equal(stages.bossOf(stage), nil)
		end
	end)

	t.test("a boss pays half its Stage's base pad reward, rounded down", function()
		expectBig(stages.bossReward(10), N(343)) -- 687 / 2
		expectBig(stages.bossReward(1), N(5))
		expectBig(stages.bossReward(3), N(13))
	end)

	t.test("clearing a Stage only raises the highest Stage cleared", function()
		expect.equal(stages.highestAfterClear(0, 1), 1)
		expect.equal(stages.highestAfterClear(1, 2), 2)
		expect.equal(stages.highestAfterClear(5, 3), 5)
	end)

	t.test("a Stage number that is not a whole number >= 1 is a bug", function()
		for _, stage in { 0, -1, 1.5, 0 / 0, math.huge } do
			expect.throws(function()
				stages.recommendedPower(stage)
			end)
			expect.throws(function()
				stages.trophiesOf(stage)
			end)
		end
	end)

	t.test("refuses a stages config with a typo", function()
		local function config(changes)
			local base = {
				recommendedPower = { first = 100, growth = 2.5 },
				trophies = { first = 10, growth = 1.6 },
				enemies = { min = 5, max = 8, hitsToDefeat = 5, hitsToDefeatPlayer = 10, shooterShare = 0.3 },
				bosses = { { stage = 10, horde = true } },
				bossReward = 0.5,
			}
			for key, value in changes do
				base[key] = value
			end
			return base
		end
		expect.equal(Stages.validate(config({})), nil)
		for _, bad in {
			config({ recommendedPower = { first = 0, growth = 2.5 } }),
			config({ trophies = { first = 10, growth = 0.5 } }),
			config({ enemies = { min = 0, max = 8, hitsToDefeat = 5, hitsToDefeatPlayer = 10, shooterShare = 0.3 } }),
			config({ enemies = { min = 6, max = 5, hitsToDefeat = 5, hitsToDefeatPlayer = 10, shooterShare = 0.3 } }),
			config({ enemies = { min = 5, max = 8, hitsToDefeat = 0, hitsToDefeatPlayer = 10, shooterShare = 0.3 } }),
			config({ enemies = { min = 5, max = 8, hitsToDefeat = 5, hitsToDefeatPlayer = 10, shooterShare = 1.5 } }),
			config({ bosses = { { stage = 20, horde = true }, { stage = 10, horde = true } } }),
			config({ bosses = { { stage = 10, horde = "yes" } } }),
			config({ bossReward = -1 }),
		} do
			expect.truthy(Stages.validate(bad) ~= nil)
			expect.throws(function()
				Stages.new(bad, Health.default)
			end)
		end
		expect.equal(Stages.validate(Balance.stages), nil)
	end)

	-- Player data ---------------------------------------------------------------

	t.test("a new profile has no Trophies and no Stage cleared", function()
		local data = Schema.default(1)
		expect.truthy(BigNum.isZero(Stats.trophiesOf(data)))
		expect.equal(Stats.highestStageClearedOf(data), 0)
	end)

	t.test("Trophies and the highest Stage cleared are stored and stay valid", function()
		local data = Schema.default(1)
		Stats.addTrophies(data, N(26))
		Stats.addTrophies(data, N(260))
		expectBig(Stats.trophiesOf(data), N(286))
		Stats.setTrophies(data, BigNum.new(4.2, 400))
		expectBig(Stats.trophiesOf(data), BigNum.new(4.2, 400))
		Stats.setHighestStageCleared(data, 35)
		expect.equal(Stats.highestStageClearedOf(data), 35)
		expect.equal(Schema.validate(data), nil)
	end)
end
