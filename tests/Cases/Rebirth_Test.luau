-- Tests for the Rebirth rules (Shared.rules.Rebirth) and the server feature
-- (ServerScriptService.Server.features.Rebirth). PlayerData is replaced by an
-- in-memory stand-in that follows the real rule: data is readable and
-- changes only while the status is "ready", through a validated copy.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local RebirthFeature = require(server.features.Rebirth)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Contract = require(shared.net.Contract)
	local Progression = require(shared.rules.Progression)
	local Rebirth = require(shared.rules.Rebirth)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Rebirth.default
	local PLAYER = { Name = "Tester" }

	local function expectBig(actual, expected)
		if not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	-- Rules -----------------------------------------------------------------

	t.test("the n-th Rebirth needs Level 5n, from the Balance", function()
		expect.equal(Balance.rebirth.levelsPerRebirth, 5)
		expect.equal(rules.requiredLevel(0), 5)
		expect.equal(rules.requiredLevel(1), 10)
		expect.equal(rules.requiredLevel(2), 15)
		expect.equal(rules.requiredLevel(99), 500)
		expectBig(rules.requiredPower(0), N(439))
		expectBig(rules.requiredPower(1), Progression.default.requiredFor(10))
	end)

	t.test("allowed exactly when the Power reaches the required Level", function()
		expect.falsy(rules.canRebirth(N(438), 0))
		expect.truthy(rules.canRebirth(N(439), 0))
		-- Agrees with the Level reading for every Power around the first two.
		for power = 0, 1400, 7 do
			for rebirths = 0, 1 do
				local byLevel = Progression.default.levelOf(N(power)) >= rules.requiredLevel(rebirths)
				expect.equal(rules.canRebirth(N(power), rebirths), byLevel)
			end
		end
	end)

	t.test("progress towards the next Rebirth goes from 0 to 1", function()
		expect.equal(rules.progressOf(BigNum.ZERO, 0), 0)
		expect.truthy(math.abs(rules.progressOf(N(219.5), 0) - 0.5) < 1e-9)
		expect.equal(rules.progressOf(N(439), 0), 1)
		expect.equal(rules.progressOf(N(1e9), 0), 1) -- extra Levels do not go past 1
	end)

	t.test("with k = 1 the multiplier is the number of Rebirths plus one", function()
		expect.equal(Balance.rebirth.multiplier.k, 1)
		for rebirths = 0, 1000 do
			expectBig(rules.multiplierOf(rebirths), N(rebirths + 1))
		end
	end)

	t.test("k is really used: M(n) = (n + 1)^k", function()
		local squared = Rebirth.new({ levelsPerRebirth = 5, multiplier = { k = 2 } }, Progression.default)
		expectBig(squared.multiplierOf(0), N(1))
		expectBig(squared.multiplierOf(3), N(16))
		local slightly = Rebirth.new({ levelsPerRebirth = 5, multiplier = { k = 1.05 } }, Progression.default)
		local value = BigNum.toNumber(slightly.multiplierOf(9))
		expect.truthy(math.abs(value - 10 ^ 1.05) < 1e-9)
		-- Each Rebirth is a little better than with k = 1.
		expect.truthy(BigNum.gt(slightly.multiplierOf(9), rules.multiplierOf(9)))
	end)

	t.test("refuses an invalid rebirth config", function()
		local progression = Progression.default
		for _, config in {
			{ levelsPerRebirth = 0, multiplier = { k = 1 } },
			{ levelsPerRebirth = 2.5, multiplier = { k = 1 } },
			{ levelsPerRebirth = 5, multiplier = { k = 0 } },
			{ levelsPerRebirth = 5, multiplier = { k = -1 } },
			{ levelsPerRebirth = 5, multiplier = { k = math.huge } },
			{ levelsPerRebirth = 5, multiplier = {} },
			{ levelsPerRebirth = 5 },
		} do
			expect.truthy(Rebirth.validate(config, progression) ~= nil)
			expect.throws(function()
				Rebirth.new(config, progression)
			end)
		end
		-- The first Rebirth must need a Level above the start Level.
		local late = Progression.new({ curve = "exponential", startLevel = 5, base = 65, growth = 1.15 })
		expect.truthy(Rebirth.validate({ levelsPerRebirth = 5, multiplier = { k = 1 } }, late) ~= nil)
		expect.equal(Rebirth.validate(Balance.rebirth, progression), nil)
	end)

	-- Feature ---------------------------------------------------------------

	local function deepCopy(value)
		if type(value) ~= "table" then
			return value
		end
		local copy = {}
		for key, child in value do
			copy[key] = deepCopy(child)
		end
		return copy
	end

	local function setup(status, owns)
		local env = { status = status or "ready", data = Schema.default(1000), handlers = {}, updates = 0, sent = {}, owns = owns }
		env.playerData = {
			get = function(_player)
				return if env.status == "ready" then env.data else nil
			end,
			update = function(_player, mutator)
				if env.status ~= "ready" then
					return false
				end
				local draft = deepCopy(env.data)
				mutator(draft)
				assert(Schema.validate(draft) == nil, "the Rebirth produced invalid data")
				env.data = draft
				env.updates += 1
				return true
			end,
		}
		env.net = {
			on = function(name, handler)
				env.handlers[name] = handler
			end,
			send = function(name, _player, payload)
				table.insert(env.sent, { name = name, payload = payload })
			end,
		}
		env.feature = RebirthFeature.new({
			net = env.net,
			playerData = env.playerData,
			entitlements = {
				has = function(_player, name)
					return env.owns == true and name == "autoRebirth"
				end,
			},
			onHeartbeat = function(callback)
				env.beat = callback
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
		})
		env.feature.init()
		return env
	end

	local function setPower(env, power)
		Stats.setPower(env.data, power)
	end

	t.test("Auto Rebirth (pass): on for owners, rebirths by itself, off when the pass goes", function()
		local stranger = setup()
		expect.falsy(stranger.feature.setAuto(PLAYER, true))
		expect.equal(stranger.sent[1].payload.owned, false)
		local env = setup("ready", true)
		expect.truthy(env.feature.setAuto(PLAYER, true))
		setPower(env, N(439))
		env.beat(Balance.passes.autoRebirthEvery)
		expect.equal(Stats.rebirthsOf(env.data), 1)
		env.owns = false
		env.beat(Balance.passes.autoRebirthEvery)
		expect.falsy(env.feature.autoOf(PLAYER))
		env.owns = true
		env.feature.setAuto(PLAYER, true)
		env.left(PLAYER)
		expect.falsy(env.feature.autoOf(PLAYER))
	end)

	t.test("below the requirement nothing happens", function()
		local env = setup()
		setPower(env, N(438))
		expect.falsy(env.feature.rebirth(PLAYER))
		expectBig(Stats.powerOf(env.data), N(438))
		expect.equal(Stats.rebirthsOf(env.data), 0)
		expect.equal(env.updates, 0)
	end)

	t.test("at the requirement: Power back to zero, one more Rebirth, clicks worth x2", function()
		local env = setup()
		setPower(env, N(439))
		expect.truthy(env.feature.rebirth(PLAYER))
		expectBig(Stats.powerOf(env.data), BigNum.ZERO)
		expect.equal(Stats.rebirthsOf(env.data), 1)
		expect.equal(Progression.default.levelOf(Stats.powerOf(env.data)), 0)
		expectBig(Stats.clickGain(env.data), N(2 * Balance.click.power))
	end)

	t.test("one Rebirth at a time: extra Levels are lost", function()
		local env = setup()
		setPower(env, rules.requiredPower(10)) -- enough Level for 11 Rebirths
		expect.truthy(env.feature.rebirth(PLAYER))
		expect.equal(Stats.rebirthsOf(env.data), 1)
		expectBig(Stats.powerOf(env.data), BigNum.ZERO)
		expect.falsy(env.feature.rebirth(PLAYER)) -- nothing left to spend
		expect.equal(Stats.rebirthsOf(env.data), 1)
	end)

	t.test("the second Rebirth needs Level 10", function()
		local env = setup()
		Stats.setRebirths(env.data, 1)
		setPower(env, BigNum.sub(rules.requiredPower(1), N(1)))
		expect.falsy(env.feature.rebirth(PLAYER))
		setPower(env, rules.requiredPower(1))
		expect.truthy(env.feature.rebirth(PLAYER))
		expect.equal(Stats.rebirthsOf(env.data), 2)
	end)

	t.test("nothing happens unless the data may change, and nothing is queued", function()
		for _, status in { "loading", "paused", "failed", "leaving" } do
			local env = setup(status)
			setPower(env, N(1e6))
			expect.falsy(env.feature.rebirth(PLAYER))
			env.status = "ready"
			expect.equal(Stats.rebirthsOf(env.data), 0)
			expectBig(Stats.powerOf(env.data), N(1e6))
		end
	end)

	t.test("the Rebirth remote reaches the feature and carries nothing", function()
		local env = setup()
		setPower(env, N(439))
		env.handlers.Rebirth(PLAYER)
		expect.equal(Stats.rebirthsOf(env.data), 1)
		local definition = Contract.toServer.Rebirth
		expect.truthy(definition.validate())
		expect.falsy(definition.validate(1))
		expect.falsy(definition.validate({ rebirths = 100 }))
		expect.equal(definition.burst, 2)
		expect.equal(definition.perSecond, 1)
	end)
end
