-- Tests for the Power bubbles: the rules (Shared.rules.Bubbles, with a fake
-- random), the server feature (with a pretend world) and the client's state
-- that will show a popped bubble's gain (state/PlayerStats).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local shared = game:GetService("ReplicatedStorage").Shared
	local BubbleRules = require(shared.rules.Bubbles)
	local BubblesFeature = require(server.features.Bubbles)
	local PlayerStats = require(client.state.PlayerStats)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber

	local function expectBig(actual, expected)
		if not actual or not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {actual and BigNum.serialize(actual) or "nil"}`, 2)
		end
	end

	local function always(value)
		return function()
			return value
		end
	end

	-- Rules -------------------------------------------------------------------

	t.test("the approved numbers", function()
		local config = Balance.bubbles
		expect.equal(config.rollInterval, 1)
		expect.equal(config.maxOnScreen, 3)
		expect.equal(config.lifetime, 5.5)
		expect.equal(config.guaranteeAfter, 10)
		local approved = { { 2, 0.10, 10 }, { 3, 0.05, 5 }, { 5, 0.025, 2.5 }, { 10, 0.01, 1 } }
		expect.equal(#config.types, #approved)
		for index, row in approved do
			expect.equal(config.types[index].multiplier, row[1])
			expect.equal(config.types[index].chance, row[2])
			expect.equal(config.types[index].weight, row[3])
		end
		expect.equal(BubbleRules.validate(config), nil)
	end)

	t.test("refuses a config with a typo", function()
		local function config(change)
			local result = {
				rollInterval = 1,
				maxOnScreen = 3,
				lifetime = 5,
				guaranteeAfter = 10,
				types = { { multiplier = 2, chance = 0.1, weight = 1 }, { multiplier = 3, chance = 0.1, weight = 1 } },
			}
			change(result)
			return result
		end
		expect.equal(BubbleRules.validate(config(function() end)), nil)
		for _, change in {
			function(c) c.rollInterval = 0 end,
			function(c) c.maxOnScreen = 0 end,
			function(c) c.maxOnScreen = 2.5 end,
			function(c) c.lifetime = -1 end,
			function(c) c.guaranteeAfter = math.huge end,
			function(c) c.types = {} end,
			function(c) c.types[2].multiplier = 2 end,
			function(c) c.types[1].multiplier = 1 end,
			function(c) c.types[1].chance = 1.5 end,
			function(c) c.types[1].weight = -1 end,
			function(c) c.types[1].weight, c.types[2].weight = 0, 0 end,
		} do
			expect.truthy(BubbleRules.validate(config(change)) ~= nil)
			expect.throws(function()
				BubbleRules.new(config(change), always(0))
			end)
		end
	end)

	t.test("each type rolls its own chance, the rarest first", function()
		local none = BubbleRules.new(Balance.bubbles, always(0.5))
		expect.equal(#none.roll(), 0)
		local all = BubbleRules.new(Balance.bubbles, always(0))
		expect.equal(table.concat(all.roll(), ","), "10,5,3,2")
		-- 0.03 is under the chances of x2 (10%) and x3 (5%) only.
		local some = BubbleRules.new(Balance.bubbles, always(0.03))
		expect.equal(table.concat(some.roll(), ","), "3,2")
	end)

	t.test("the guaranteed bubble's draw follows the weights", function()
		local random = Random.new(71)
		local rules = BubbleRules.new(Balance.bubbles, function()
			return random:NextNumber()
		end)
		local counts = {}
		local draws = 18500
		for _ = 1, draws do
			local multiplier = rules.pick()
			counts[multiplier] = (counts[multiplier] or 0) + 1
		end
		for multiplier, weight in { [2] = 10, [3] = 5, [5] = 2.5, [10] = 1 } do
			local share = counts[multiplier] / draws
			expect.truthy(math.abs(share - weight / 18.5) < 0.01)
		end
	end)

	local function advance(spawner, seconds, onScreen)
		local appeared = {}
		for _ = 1, seconds * 64 do
			for _, multiplier in spawner.advance(1 / 64, onScreen or 0) do
				table.insert(appeared, multiplier)
			end
		end
		return appeared
	end

	t.test("with no luck, one is guaranteed every 10 seconds", function()
		local spawner = BubbleRules.new(Balance.bubbles, always(0.99)).newSpawner()
		expect.equal(#advance(spawner, 9), 0)
		expect.equal(#advance(spawner, 1), 1)
		expect.equal(#advance(spawner, 9), 0) -- the wait starts over
		expect.equal(#advance(spawner, 1), 1)
		expect.equal(#advance(spawner, 100), 10)
	end)

	t.test("never more than the maximum; a full screen holds the guarantee", function()
		local spawner = BubbleRules.new(Balance.bubbles, always(0)).newSpawner()
		expect.equal(table.concat(advance(spawner, 1), ","), "10,5,3") -- room for 3
		expect.equal(#advance(spawner, 30, 3), 0)
		local waiting = BubbleRules.new(Balance.bubbles, always(0.99)).newSpawner()
		expect.equal(#advance(waiting, 15, 3), 0) -- due, but no room
		expect.equal(#waiting.advance(1 / 64, 2), 1) -- as soon as there is
	end)

	-- Server -------------------------------------------------------------------

	local PLAYER, OTHER = { Name = "Tester" }, { Name = "Other" }

	local function setup(random)
		local env = {
			time = 0,
			pad = { [PLAYER] = 1, [OTHER] = nil },
			players = { PLAYER, OTHER },
			data = Schema.default(1),
			ready = true,
			sent = {},
		}
		Stats.setRebirths(env.data, 3) -- x4, pad 1 makes it x12
		env.feature = BubblesFeature.new({
			net = {
				on = function(name, handler)
					env.handler = { name = name, run = handler }
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				update = function(_player, mutator)
					if not env.ready then
						return false
					end
					mutator(env.data)
					return true
				end,
			},
			activePad = function(player)
				return env.pad[player]
			end,
			players = function()
				return env.players
			end,
			clock = function()
				return env.time
			end,
			random = random or always(0.99),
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

	local function run(env, seconds)
		for _ = 1, seconds * 64 do
			env.time += 1 / 64
			env.heartbeat(1 / 64)
		end
	end

	local function spawned(env)
		local list = {}
		for _, message in env.sent do
			if message.name == "BubbleSpawned" then
				table.insert(list, message)
			end
		end
		return list
	end

	t.test("only players on a pad get bubbles, and they are told", function()
		local env = setup()
		run(env, 10)
		local list = spawned(env)
		expect.equal(#list, 1)
		expect.equal(list[1].player, PLAYER)
		expect.equal(list[1].payload.lifetime, 5.5)
		expect.truthy(list[1].payload.id >= 1)
		expect.truthy(list[1].payload.multiplier >= 2)
	end)

	t.test("a collected bubble is worth its multiplier in clicks, once", function()
		local env = setup(always(0)) -- every type comes up
		run(env, 1)
		local list = spawned(env)
		expect.equal(#list, 3)
		expect.equal(list[1].payload.multiplier, 10)
		expect.truthy(env.feature.collect(PLAYER, list[1].payload.id))
		expectBig(Stats.powerOf(env.data), N(120)) -- 10 clicks of 12
		expect.falsy(env.feature.collect(PLAYER, list[1].payload.id))
		expectBig(Stats.powerOf(env.data), N(120))
		env.handler.run(PLAYER, list[2].payload.id) -- through the remote
		expect.equal(env.handler.name, "CollectBubble")
		expectBig(Stats.powerOf(env.data), N(180))
	end)

	t.test("refuses unknown, someone else's, expired and off-pad bubbles", function()
		local env = setup(always(0))
		run(env, 1)
		local id = spawned(env)[1].payload.id
		expect.falsy(env.feature.collect(PLAYER, 999))
		expect.falsy(env.feature.collect(OTHER, id))
		env.pad[PLAYER] = nil
		expect.falsy(env.feature.collect(PLAYER, id))
		env.pad[PLAYER] = 1
		env.time = 1 + 5.5 + 0.7 -- a click on the last moment still travels
		expect.truthy(env.feature.collect(PLAYER, id))
		local second = spawned(env)[2].payload.id
		env.time = 1 + 5.5 + 0.8
		expect.falsy(env.feature.collect(PLAYER, second))
		expectBig(Stats.powerOf(env.data), N(120))
	end)

	t.test("at most three at once, and expired ones make room", function()
		local env = setup(always(0))
		run(env, 5)
		expect.equal(#spawned(env), 3)
		run(env, 2) -- the first three expired at about 6.5 s
		expect.equal(#spawned(env), 6)
	end)

	t.test("stepping off clears them and says so; the wait is kept", function()
		local env = setup()
		run(env, 7)
		env.pad[PLAYER] = nil
		run(env, 20)
		expect.equal(#spawned(env), 0) -- no time counted off the pads
		env.pad[PLAYER] = 1
		run(env, 3) -- 7 + 3 = 10 s on pads
		expect.equal(#spawned(env), 1)
		local id = spawned(env)[1].payload.id
		env.pad[PLAYER] = nil
		run(env, 1)
		expect.equal(env.sent[#env.sent].name, "BubblesCleared")
		env.pad[PLAYER] = 1
		expect.falsy(env.feature.collect(PLAYER, id))
	end)

	t.test("while the data cannot change the bubble is lost, and leaving forgets all", function()
		local env = setup(always(0))
		run(env, 1)
		local list = spawned(env)
		env.ready = false
		expect.falsy(env.feature.collect(PLAYER, list[1].payload.id))
		env.ready = true
		expect.falsy(env.feature.collect(PLAYER, list[1].payload.id))
		env.left(PLAYER)
		expect.falsy(env.feature.collect(PLAYER, list[2].payload.id))
		expectBig(Stats.powerOf(env.data), BigNum.ZERO)
	end)

	-- Client state -------------------------------------------------------------

	t.test("the client predicts a bubble's gain only while ready, with the pad", function()
		local published = {}
		local stats = PlayerStats.new(function()
			return 0
		end, function(shown)
			table.insert(published, shown)
		end)
		expect.falsy(stats.ready())
		expect.equal(stats.predict(10), nil)
		local data = Schema.default(1)
		Stats.setRebirths(data, 3)
		Stats.setPower(data, N(1000))
		stats.onState({ status = "ready", data = data })
		stats.setPad(1)
		expect.truthy(stats.ready())
		expectBig(stats.predict(10), N(120))
		local last = published[#published]
		expectBig(last.power, N(1120))
		expect.equal(last.pad, 1)
		stats.onState({ status = "paused", data = data })
		expect.falsy(stats.ready())
		expectBig(published[#published].power, N(1000))
	end)
end
