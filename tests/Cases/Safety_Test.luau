-- Safety tests: one player's error never stops the others in the per-player
-- loops (auto-click, pads), and free-for-testing purchases exist only in the
-- test experience.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local PerPlayer = require(server.platform.PerPlayer)
	local Entitlements = require(server.platform.Entitlements)
	local AutoClick = require(server.features.AutoClick)
	local TrainingPads = require(server.features.TrainingPads)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	t.test("a failing player is reported once and the work of others goes on", function()
		local logs = {}
		local guard = PerPlayer.new("thing", function(message)
			table.insert(logs, message)
		end)
		local bad, good = { Name = "Bad" }, { Name = "Good" }
		local done = 0
		for _ = 1, 50 do
			expect.falsy(guard.run(bad, function()
				error("boom")
			end))
			expect.truthy(guard.run(good, function()
				done += 1
			end))
		end
		expect.equal(done, 50)
		expect.equal(#logs, 1)
		expect.truthy(string.find(logs[1], "thing failed for Bad", 1, true) ~= nil)
		expect.truthy(string.find(logs[1], "boom", 1, true) ~= nil)
	end)

	-- Three good players around one whose data always raises.
	local function world()
		local env = { logs = {}, players = {}, data = {} }
		for _, name in { "A", "Bad", "B", "C" } do
			local player = { Name = name }
			table.insert(env.players, player)
			env.data[player] = Schema.default(1)
			Stats.setRebirths(env.data[player], 2)
		end
		env.playerData = {
			get = function(player)
				if player.Name == "Bad" and env.getFails then
					error("broken get")
				end
				return env.data[player]
			end,
			update = function(player, mutator)
				if player.Name == "Bad" then
					error("broken update")
				end
				mutator(env.data[player])
				return true
			end,
		}
		env.log = function(message)
			table.insert(env.logs, message)
		end
		return env
	end

	local function expectGoodPlayers(env, power)
		for _, player in env.players do
			local expected = if player.Name == "Bad" then 0 else power
			local actual = BigNum.toNumber(Stats.powerOf(env.data[player]))
			if actual ~= expected then
				error(`{player.Name}: expected {expected}, got {actual}`, 2)
			end
		end
	end

	t.test("auto-click: one broken player does not stop the others", function()
		local env = world()
		local feature = AutoClick.new({
			net = { on = function() end, send = function() end },
			playerData = env.playerData,
			entitlements = { has = function() return true end },
			onHeartbeat = function() end,
			onPlayerLeft = function() end,
			log = env.log,
		})
		for _, player in env.players do
			feature.setMode(player, "free")
		end
		for _ = 1, 128 do -- 2 s: 8 clicks of x3
			feature.step(1 / 64)
		end
		expectGoodPlayers(env, 24)
		expect.equal(#env.logs, 1)
	end)

	t.test("pads: one broken player does not stop the others' check or passive Power", function()
		local env = world()
		env.getFails = true
		local sent = 0
		local feature = TrainingPads.new({
			net = {
				send = function()
					sent += 1
				end,
			},
			playerData = env.playerData,
			pads = function()
				return { { index = 1, zone = CFrame.new(0, 5, 0), size = Vector3.new(16, 10, 16) } }
			end,
			players = function()
				return env.players
			end,
			positionOf = function()
				return Vector3.new(0, 3, 0)
			end,
			onHeartbeat = function() end,
			onPlayerLeft = function() end,
			log = env.log,
		})
		for _ = 1, 3 do
			feature.check()
		end
		expect.equal(sent, 3) -- the three good players, once each
		expect.equal(#env.logs, 1)
		for _ = 1, 64 do -- 1 s: 3 passive clicks of x9
			feature.step(1 / 64)
		end
		expectGoodPlayers(env, 27)

		-- Now the check succeeds for the broken one, and its update fails.
		env.getFails = false
		feature.check()
		for _ = 1, 64 do
			feature.step(1 / 64)
		end
		expectGoodPlayers(env, 54)
		expect.equal(#env.logs, 2)
	end)

	t.test("free-for-testing purchases exist only in the test experience", function()
		local player = { Name = "Anyone" }
		expect.truthy(Entitlements.new(10780131646).has(player, "opAuto"))
		for _, universe in { 0, 1, 123456, 10780131645 } do
			expect.falsy(Entitlements.new(universe).has(player, "opAuto"))
		end
		expect.falsy(Entitlements.new(10780131646).has(player, "autoRebirth"))
		expect.equal(Entitlements.has(player, "opAuto"), game.GameId == 10780131646)
	end)
end
