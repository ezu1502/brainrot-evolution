-- Tests for the auto-clickers: the Pacer (Shared.core.Pacer) and the server
-- feature (ServerScriptService.Server.features.AutoClick), driven by hand
-- with a stand-in PlayerData that follows the real rule (changes only while
-- "ready", through a validated copy).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local AutoClick = require(server.features.AutoClick)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Pacer = require(shared.core.Pacer)
	local Balance = require(shared.config.Balance)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	-- Pacer -------------------------------------------------------------------

	t.test("the Pacer gives exactly the rate over time, whatever the frames", function()
		local pacer = Pacer.new(3, 1)
		local total = 0
		for _ = 1, 640 do -- 10 s of 1/64 s frames (exact in binary)
			total += pacer.step(1 / 64)
		end
		expect.equal(total, 30)
		local fast = Pacer.new(20, 1)
		total = 0
		-- Uneven frames: 96 of 1/32 s and 96 of 1/64 s = 4.5 s.
		for index = 1, 192 do
			total += fast.step(if index % 2 == 0 then 1 / 32 else 1 / 64)
		end
		expect.equal(total, 90)
	end)

	t.test("the Pacer caps a long stall and ignores nonsense steps", function()
		local pacer = Pacer.new(20, 1)
		expect.equal(pacer.step(30), 20) -- 30 s frozen: only 1 s worth
		expect.equal(pacer.step(0), 0)
		expect.equal(pacer.step(-1), 0)
		expect.equal(pacer.step(0 / 0), 0)
		pacer.step(0.04) -- 0.8 carried
		pacer.reset()
		expect.equal(pacer.step(0.025), 0) -- 0.5: the carried 0.8 is gone
		expect.throws(function()
			Pacer.new(0, 1)
		end)
		expect.throws(function()
			Pacer.new(3, math.huge)
		end)
	end)

	-- Feature -------------------------------------------------------------------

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

	local function setup(options)
		options = options or {}
		local env = {
			status = "ready",
			data = Schema.default(1),
			handlers = {},
			sent = {},
			owned = if options.owned == nil then true else options.owned,
		}
		env.feature = AutoClick.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				update = function(_player, mutator)
					if env.status ~= "ready" then
						return false
					end
					local draft = deepCopy(env.data)
					mutator(draft)
					assert(Schema.validate(draft) == nil, "auto click produced invalid data")
					env.data = draft
					return true
				end,
			},
			entitlements = {
				has = function(_player, name)
					return name == "opAuto" and env.owned
				end,
			},
			onHeartbeat = function(callback)
				env.heartbeat = callback
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
		})
		env.feature.init()
		env.feature.start()
		return env
	end

	local PLAYER = { Name = "Tester" }

	local function run(env, seconds)
		for _ = 1, seconds * 64 do
			env.heartbeat(1 / 64)
		end
	end

	local function power(env)
		return BigNum.toNumber(Stats.powerOf(env.data))
	end

	t.test("everyone starts OFF: nothing is added", function()
		local env = setup()
		expect.equal(env.feature.modeOf(PLAYER), "off")
		run(env, 2)
		expect.equal(power(env), 0)
	end)

	t.test("free adds 4 clicks a second, OP adds 20", function()
		expect.equal(Balance.autoClick.free.perSecond, 4)
		expect.equal(Balance.autoClick.op.perSecond, 20)
		local env = setup()
		env.handlers.SetAutoClick(PLAYER, "free")
		run(env, 4)
		expect.equal(power(env), 16)
		env.handlers.SetAutoClick(PLAYER, "op")
		run(env, 2)
		expect.equal(power(env), 16 + 40)
		env.handlers.SetAutoClick(PLAYER, "off")
		run(env, 2)
		expect.equal(power(env), 56)
	end)

	t.test("auto clicks are worth a hand click, Rebirth multiplier included", function()
		local env = setup()
		Stats.setRebirths(env.data, 2) -- x3
		env.handlers.SetAutoClick(PLAYER, "free")
		run(env, 1)
		expect.equal(power(env), 12)
	end)

	t.test("only one mode at a time", function()
		local env = setup()
		env.feature.setMode(PLAYER, "free")
		env.feature.setMode(PLAYER, "op")
		expect.equal(env.feature.modeOf(PLAYER), "op")
		run(env, 1)
		expect.equal(power(env), 20) -- not 24
	end)

	t.test("OP needs the entitlement; without it the mode stays OFF", function()
		local env = setup({ owned = false })
		expect.equal(env.feature.setMode(PLAYER, "op"), "off")
		run(env, 1)
		expect.equal(power(env), 0)
		local last = env.sent[#env.sent]
		expect.equal(last.name, "AutoClickState")
		expect.equal(last.payload.mode, "off")
		expect.equal(last.payload.opOwned, false)
	end)

	t.test("every change is answered with the state, opOwned included", function()
		local env = setup()
		env.handlers.SetAutoClick(PLAYER, "off")
		env.handlers.SetAutoClick(PLAYER, "free")
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[1].payload.mode, "off")
		expect.equal(env.sent[1].payload.opOwned, true)
		expect.equal(env.sent[2].payload.mode, "free")
		expect.equal(env.sent[2].player, PLAYER)
	end)

	t.test("nothing counts unless the data may change, and nothing is credited later", function()
		local env = setup()
		env.handlers.SetAutoClick(PLAYER, "op")
		env.status = "paused"
		run(env, 3)
		expect.equal(power(env), 0)
		env.status = "ready"
		run(env, 1)
		expect.equal(power(env), 20) -- only the second after the pause
	end)

	t.test("leaving forgets the player: a new join starts OFF", function()
		local env = setup()
		env.handlers.SetAutoClick(PLAYER, "free")
		env.left(PLAYER)
		expect.equal(env.feature.modeOf(PLAYER), "off")
		run(env, 2)
		expect.equal(power(env), 0)
	end)

	t.test("a server stall does not pour out clicks", function()
		local env = setup()
		env.handlers.SetAutoClick(PLAYER, "op")
		env.heartbeat(30) -- 30 s frozen
		expect.equal(power(env), 20)
	end)

	t.test("huge Power stays valid under auto clicks", function()
		local env = setup()
		Stats.setPower(env.data, BigNum.new(9.9, 300))
		env.handlers.SetAutoClick(PLAYER, "op")
		run(env, 1)
		expect.equal(Schema.validate(env.data), nil)
		expect.truthy(BigNum.gte(Stats.powerOf(env.data), BigNum.new(9.9, 300)))
	end)
end
