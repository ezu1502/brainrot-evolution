-- Tests for the test tools (Server.features.TestTools): Power and Rebirths
-- set at once, only in the test experience, after freezing the session.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local TestTools = require(server.features.TestTools)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local PLAYER = { Name = "Tester" }

	local function setup(options)
		options = options or {}
		local env = {
			data = Schema.default(1),
			frozen = false,
			hasSession = options.hasSession ~= false,
			allowed = options.allowed ~= false,
			logs = {},
		}
		env.tools = TestTools.new({
			playerData = {
				update = function(_player, mutator)
					mutator(env.data)
					return true
				end,
				freeze = function()
					if not env.hasSession then
						return false
					end
					env.frozen = true
					return true
				end,
			},
			entitlements = {
				has = function(_player, name)
					return env.allowed and name == "testTools"
				end,
			},
			onPlayer = function() end,
			log = function(message)
				table.insert(env.logs, message)
			end,
			grantPotion = function(_player, kind, seconds)
				if kind ~= "luck" and kind ~= "power" and kind ~= "trophy" then
					return false
				end
				env.potions = env.potions or {}
				table.insert(env.potions, { kind = kind, seconds = seconds })
				return true
			end,
			testBuy = function(_player, key)
				env.bought = env.bought or {}
				table.insert(env.bought, key)
				return key == "opAuto"
			end,
		})
		return env
	end

	t.test("reads a Power from a number or its text", function()
		local cases = {
			{ 400000, BigNum.fromNumber(400000) },
			{ "400000", BigNum.fromNumber(400000) },
			{ "4e5", BigNum.fromNumber(400000) },
			{ "1.5e400", BigNum.new(1.5, 400) },
			{ 0, BigNum.ZERO },
		}
		for _, case in cases do
			local power = TestTools.parsePower(case[1])
			if not power or not BigNum.eq(power, case[2]) then
				error(`{tostring(case[1])} read wrong`)
			end
		end
		for _, bad in { -1, "abc", "", true, {}, 0 / 0, math.huge, "1e1.5" } do
			expect.equal(TestTools.parsePower(bad), nil)
		end
	end)

	t.test("sets the Power and freezes the session first", function()
		local env = setup()
		expect.truthy(env.tools.setPower(PLAYER :: any, "4e5"))
		expect.truthy(env.frozen)
		expect.truthy(BigNum.eq(Stats.powerOf(env.data), BigNum.fromNumber(400000)))
		expect.truthy(string.find(env.logs[#env.logs], "NOT be saved", 1, true) ~= nil)
	end)

	t.test("sets the Rebirths", function()
		local env = setup()
		expect.truthy(env.tools.setRebirths(PLAYER :: any, 8))
		expect.equal(Stats.rebirthsOf(env.data), 8)
		expect.truthy(env.frozen)
		expect.falsy(env.tools.setRebirths(PLAYER :: any, 2.5))
		expect.falsy(env.tools.setRebirths(PLAYER :: any, -1))
	end)

	t.test("sets the highest Stage cleared", function()
		local env = setup()
		expect.truthy(env.tools.setHighestStage(PLAYER :: any, 6))
		expect.equal(Stats.highestStageClearedOf(env.data), 6)
		expect.truthy(env.frozen)
		expect.falsy(env.tools.setHighestStage(PLAYER :: any, -2))
	end)

	t.test("sets the Trophies", function()
		local env = setup()
		expect.truthy(env.tools.setTrophies(PLAYER :: any, "1e6"))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.fromNumber(1e6)))
		expect.truthy(env.frozen)
		expect.falsy(env.tools.setTrophies(PLAYER :: any, "lots"))
	end)

	t.test("sets an Upgrade's level, kept within its maximum", function()
		local Upgrades = require(shared.rules.Upgrades)
		local env = setup()
		expect.truthy(env.tools.setUpgrade(PLAYER :: any, "damage=5"))
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 5)
		expect.truthy(env.frozen)
		expect.truthy(env.tools.setUpgrade(PLAYER :: any, " moveSpeed = 999 "))
		expect.equal(Stats.upgradeLevelOf(env.data, "moveSpeed"), Upgrades.default.maxLevel("moveSpeed"))
		expect.falsy(env.tools.setUpgrade(PLAYER :: any, "jetpack=1"))
		expect.falsy(env.tools.setUpgrade(PLAYER :: any, "damage"))
		expect.falsy(env.tools.setUpgrade(PLAYER :: any, 5))
		expect.falsy(env.tools.setUpgrade(PLAYER :: any, ""))
	end)

	t.test("sets several Upgrades at once, or none if one is wrong", function()
		local env = setup()
		expect.truthy(env.tools.setUpgrade(PLAYER :: any, "moveSpeed=3, attackSpeed=4; damage=2"))
		expect.equal(Stats.upgradeLevelOf(env.data, "moveSpeed"), 3)
		expect.equal(Stats.upgradeLevelOf(env.data, "attackSpeed"), 4)
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 2)
		expect.falsy(env.tools.setUpgrade(PLAYER :: any, "damage=7, jetpack=1"))
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 2)
	end)

	t.test("gives a potion the game's way, after freezing the session", function()
		local env = setup()
		expect.truthy(env.tools.givePotion(PLAYER :: any, "luck=300"))
		expect.truthy(env.frozen)
		expect.equal(env.potions[1].kind, "luck")
		expect.equal(env.potions[1].seconds, 300)
		expect.falsy(env.tools.givePotion(PLAYER :: any, "jetpack=10"))
		expect.falsy(env.tools.givePotion(PLAYER :: any, "luck"))
		expect.falsy(env.tools.givePotion(PLAYER :: any, "luck=0"))
		expect.falsy(env.tools.givePotion(PLAYER :: any, 5))
		local outside = setup({ allowed = false })
		expect.falsy(outside.tools.givePotion(PLAYER :: any, "luck=300"))
		expect.equal(outside.potions, nil)
	end)

	t.test("simulates a purchase the game's way, after freezing the session", function()
		local env = setup()
		expect.truthy(env.tools.buy(PLAYER :: any, " opAuto "))
		expect.truthy(env.frozen)
		expect.equal(env.bought[1], "opAuto")
		expect.falsy(env.tools.buy(PLAYER :: any, "jetpack")) -- unknown: refused by the game
		expect.falsy(env.tools.buy(PLAYER :: any, 5))
		local outside = setup({ allowed = false })
		expect.falsy(outside.tools.buy(PLAYER :: any, "opAuto"))
		expect.equal(outside.bought, nil)
	end)

	t.test("does nothing outside the test experience", function()
		local env = setup({ allowed = false })
		expect.falsy(env.tools.setPower(PLAYER :: any, 1000))
		expect.falsy(env.frozen)
		expect.truthy(BigNum.isZero(Stats.powerOf(env.data)))
	end)

	t.test("changes nothing when the session cannot be frozen", function()
		local env = setup({ hasSession = false })
		expect.falsy(env.tools.setPower(PLAYER :: any, 1000))
		expect.truthy(BigNum.isZero(Stats.powerOf(env.data)))
	end)
end
