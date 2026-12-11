-- Tests for buying Upgrades on the server (Server.features.Upgrading), with
-- a pretend player data and rules of their own (numbers may change freely).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Upgrading = require(server.features.Upgrading)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Stats = require(shared.rules.Stats)
	local Upgrades = require(shared.rules.Upgrades)
	local expect = t.expect

	local N = BigNum.fromNumber
	local PLAYER = { Name = "Tester" }

	-- Real Upgrade ids (the data reads levels by id), prices of our own.
	local RULES = Upgrades.new({
		{ id = "damage", effect = { kind = "add", base = 1, step = 0.1 }, maxLevel = 3, cost = { first = 10, growth = 2 } },
		{ id = "moveSpeed", effect = { kind = "add", base = 16, step = 1 }, maxLevel = 1, cost = { first = 5, growth = 1 } },
	})

	local function setup(trophies)
		local env = { data = Schema.default(1), ready = true }
		Stats.setTrophies(env.data, N(trophies))
		env.feature = Upgrading.new({
			net = {
				on = function(name, handler)
					env.handler = { name = name, run = handler }
				end,
			},
			playerData = {
				get = function()
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator)
					if not env.ready then
						return false
					end
					local draft = table.clone(env.data)
					draft.stats = table.clone(env.data.stats)
					draft.stats.upgrades = table.clone(env.data.stats.upgrades)
					mutator(draft)
					env.data = draft
					return true
				end,
			},
			upgrades = RULES,
		})
		env.feature.init()
		return env
	end

	local function trophies(env)
		return BigNum.toNumber(Stats.trophiesOf(env.data))
	end

	t.test("buying takes the price and raises the level by one", function()
		local env = setup(100)
		expect.truthy(env.feature.buy(PLAYER :: any, "damage")) -- 10
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 1)
		expect.equal(trophies(env), 90)
		expect.truthy(env.feature.buy(PLAYER :: any, "damage")) -- 20
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 2)
		expect.equal(trophies(env), 70)
	end)

	t.test("not enough Trophies: nothing changes", function()
		local env = setup(9)
		expect.falsy(env.feature.buy(PLAYER :: any, "damage"))
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 0)
		expect.equal(trophies(env), 9)
	end)

	t.test("exactly enough Trophies is enough", function()
		local env = setup(10)
		expect.truthy(env.feature.buy(PLAYER :: any, "damage"))
		expect.equal(trophies(env), 0)
	end)

	t.test("the last level cannot be bought past", function()
		local env = setup(1000)
		expect.truthy(env.feature.buy(PLAYER :: any, "moveSpeed"))
		expect.falsy(env.feature.buy(PLAYER :: any, "moveSpeed"))
		expect.equal(Stats.upgradeLevelOf(env.data, "moveSpeed"), 1)
		expect.equal(trophies(env), 995)
	end)

	t.test("an unknown Upgrade is refused", function()
		local env = setup(1000)
		expect.falsy(env.feature.buy(PLAYER :: any, "jetpack"))
		expect.equal(trophies(env), 1000)
	end)

	t.test("refused while the data cannot change", function()
		local env = setup(1000)
		env.ready = false
		expect.falsy(env.feature.buy(PLAYER :: any, "damage"))
		env.ready = true
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 0)
	end)

	t.test("huge Trophy counts work (BigNum)", function()
		local env = setup(0)
		Stats.setTrophies(env.data, BigNum.new(5, 40))
		expect.truthy(env.feature.buy(PLAYER :: any, "damage"))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.sub(BigNum.new(5, 40), N(10))))
	end)

	t.test("the BuyUpgrade remote goes to the feature", function()
		local env = setup(100)
		expect.equal(env.handler.name, "BuyUpgrade")
		env.handler.run(PLAYER, "damage")
		expect.equal(Stats.upgradeLevelOf(env.data, "damage"), 1)
	end)
end
