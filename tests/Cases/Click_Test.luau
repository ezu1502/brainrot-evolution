-- Tests for ServerScriptService.Server.features.Click and the Click limit.
-- PlayerData is replaced by an in-memory stand-in that follows the real
-- rule: data changes only while the status is "ready", through a validated
-- copy (the real Schema is used for validation).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Click = require(server.features.Click)
	local InboundGate = require(server.platform.InboundGate)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Contract = require(shared.net.Contract)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local PLAYER = { Name = "Tester" } -- any value works as a player key here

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

	local function setup(status)
		local env = { status = status or "ready", data = Schema.default(1000), handlers = {}, updates = 0 }
		env.playerData = {
			update = function(_player, mutator)
				if env.status ~= "ready" then
					return false
				end
				local draft = deepCopy(env.data)
				mutator(draft)
				assert(Schema.validate(draft) == nil, "the click produced invalid data")
				env.data = draft
				env.updates += 1
				return true
			end,
		}
		env.net = {
			on = function(name, handler)
				assert(env.handlers[name] == nil, "handler registered twice")
				env.handlers[name] = handler
			end,
		}
		env.click = Click.new({ net = env.net, playerData = env.playerData })
		env.click.init()
		return env
	end

	local function power(env)
		return Stats.powerOf(env.data)
	end

	local function expectPower(env, expected)
		local actual = power(env)
		if not BigNum.eq(actual, expected) then
			error(`expected Power {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	t.test("one click adds the Power set in Balance", function()
		local env = setup()
		expect.truthy(env.click.click(PLAYER))
		expectPower(env, BigNum.fromNumber(Balance.click.power))
	end)

	t.test("clicks add up exactly", function()
		local env = setup()
		for _ = 1, 1000 do
			env.click.click(PLAYER)
		end
		expectPower(env, BigNum.fromNumber(1000 * Balance.click.power))
		expect.equal(env.updates, 1000)
	end)

	t.test("the Click remote reaches the feature", function()
		local env = setup()
		expect.truthy(env.handlers.Click ~= nil)
		env.handlers.Click(PLAYER)
		env.handlers.Click(PLAYER)
		expectPower(env, BigNum.fromNumber(2 * Balance.click.power))
	end)

	t.test("clicks give nothing unless the data may change, and nothing is credited later", function()
		for _, status in { "loading", "paused", "failed", "leaving" } do
			local env = setup(status)
			for _ = 1, 10 do
				expect.falsy(env.click.click(PLAYER))
			end
			expectPower(env, BigNum.ZERO)
			-- Back to normal: the earlier clicks were dropped, not queued.
			env.status = "ready"
			expectPower(env, BigNum.ZERO)
			env.click.click(PLAYER)
			expectPower(env, BigNum.fromNumber(Balance.click.power))
		end
	end)

	t.test("huge Power stays valid after a click", function()
		local env = setup()
		Stats.setPower(env.data, BigNum.new(9.99, 300))
		env.click.click(PLAYER)
		expect.equal(Schema.validate(env.data), nil)
		expect.truthy(BigNum.gte(power(env), BigNum.new(9.99, 300)))
	end)

	t.test("the Click limit comes from Balance", function()
		local definition = Contract.toServer.Click
		expect.equal(definition.burst, Balance.click.rate.burst)
		expect.equal(definition.perSecond, Balance.click.rate.perSecond)
		expect.equal(Balance.click.rate.perSecond, 20)
		expect.equal(Balance.click.rate.burst, 25)
	end)

	t.test("a Click carrying anything is refused", function()
		local validate = Contract.toServer.Click.validate
		expect.truthy(validate())
		expect.falsy(validate(1))
		expect.falsy(validate(nil))
		expect.falsy(validate(1e9))
		expect.falsy(validate({ power = "1e300" }))
	end)

	t.test("the limit: a short burst passes, then the rate; the excess is dropped", function()
		local env = { time = 0 }
		local gate = InboundGate.new(Contract.toServer.Click, function()
			return env.time
		end)
		local function countAllowed(attempts)
			local allowed = 0
			for _ = 1, attempts do
				if gate.allow(PLAYER) then
					allowed += 1
				end
			end
			return allowed
		end
		-- 40 clicks at once: only the burst passes.
		expect.equal(countAllowed(40), 25)
		-- Half a second later, half a second of the rate has refilled.
		env.time = 0.5
		expect.equal(countAllowed(40), 10)
		-- Steady clicking just under the rate (16 per second, a step exact in
		-- binary so float noise cannot lose a token): every click passes.
		for _ = 1, 100 do
			env.time += 1 / 16
			expect.equal(countAllowed(1), 1)
		end
		-- After a long pause the bucket holds at most the burst.
		env.time += 60
		expect.equal(countAllowed(40), 25)
	end)
end
