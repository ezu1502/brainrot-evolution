-- Tests for the Phase 10.5 review fixes: one player's error no longer stops
-- the loops over every player (I2), and Game Passes Roblox did not answer
-- are asked again (I1).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Boosting = require(server.features.Boosting)
	local RebirthFeature = require(server.features.Rebirth)
	local Ranking = require(server.features.Ranking)
	local Entitlements = require(server.platform.Entitlements)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local RebirthRules = require(shared.rules.Rebirth)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local BAD = { Name = "Broken", UserId = 1 }
	local GOOD = { Name = "Fine", UserId = 2 }

	-- A player data stand-in where every update of BAD raises (an unexpected
	-- bug), and GOOD works.
	local function data()
		local env = { datas = { [BAD] = Schema.default(1), [GOOD] = Schema.default(1) } }
		env.playerData = {
			get = function(player)
				return env.datas[player]
			end,
			update = function(player, mutator)
				if player == BAD then
					error("a bug")
				end
				mutator(env.datas[player])
				return true
			end,
		}
		return env
	end

	t.test("I2: the potions of the others still count down when one player errors", function()
		local env = data()
		Stats.addPotion(env.datas[BAD], "power", 60)
		Stats.addPotion(env.datas[GOOD], "power", 60)
		local feature = Boosting.new({
			net = { send = function() end },
			playerData = env.playerData,
			players = function()
				return { BAD, GOOD } :: any
			end,
			onHeartbeat = function() end,
		})
		feature.countdown(10)
		expect.equal(Stats.potionSecondsOf(env.datas[GOOD], "power"), 50)
		feature.countdown(10) -- and again: the error does not stop it either
		expect.equal(Stats.potionSecondsOf(env.datas[GOOD], "power"), 40)
	end)

	t.test("I2: Auto Rebirth goes on for the others when one player errors", function()
		local env = data()
		local need = RebirthRules.default.requiredPower(0)
		Stats.setPower(env.datas[BAD], need)
		Stats.setPower(env.datas[GOOD], need)
		local feature = RebirthFeature.new({
			net = { on = function() end, send = function() end },
			playerData = env.playerData,
			entitlements = {
				has = function()
					return true
				end,
			},
		})
		feature.setAuto(BAD :: any, true)
		feature.setAuto(GOOD :: any, true)
		feature.autoTick()
		expect.equal(Stats.rebirthsOf(env.datas[GOOD]), 1)
	end)

	t.test("I2: the rankings read the others when one player's data is broken", function()
		local env = data()
		env.datas[BAD].stats.rebirths = "broken" -- reading it raises
		Stats.setRebirths(env.datas[GOOD], 3)
		local stats = {}
		local feature = Ranking.new({
			net = { send = function() end },
			playerData = env.playerData,
			players = function()
				return { BAD, GOOD } :: any
			end,
			stores = {
				write = function() end,
				readTop = function() end,
			},
			now = function()
				return 0
			end,
			setStats = function(player, _power, rebirths)
				stats[player] = rebirths
			end,
			onHeartbeat = function() end,
			onPlayerLeft = function() end,
			onPlayerJoined = function() end,
		})
		feature.tick()
		expect.equal(stats[GOOD], 3)
		expect.equal(stats[BAD], nil)
	end)

	local function entitlements(answers, waits, logs)
		local calls = 0
		return Entitlements.new(123, {
			ownsPass = function(_player, id)
				calls += 1
				local answer = table.remove(answers[id], 1)
				if answer == "error" then
					error("Roblox did not answer")
				end
				return answer == true
			end,
			testPaid = function()
				return false
			end,
			passIds = { powerX2 = 11, autoHatch = 22 },
			wait = function(seconds)
				table.insert(waits, seconds)
			end,
			log = function(message)
				table.insert(logs, message)
			end,
		}), function()
			return calls
		end
	end

	t.test("I1: a pass Roblox did not answer is asked again, and found", function()
		local waits, logs = {}, {}
		local player = { Name = "Payer" } :: any
		local fake, calls = entitlements({ [11] = { "error", "error", true }, [22] = { false } }, waits, logs)
		local told = 0
		fake.onChange(function()
			told += 1
		end)
		fake.load(player)
		expect.truthy(fake.has(player, "powerX2"))
		expect.falsy(fake.has(player, "autoHatch"))
		expect.equal(calls(), 4) -- autoHatch once, powerX2 three times
		expect.equal(table.concat(waits, ","), `{Entitlements.RETRY_WAITS[1]},{Entitlements.RETRY_WAITS[2]}`)
		expect.equal(told, 2) -- the first answers, then the pass found
		expect.equal(#logs, 0)
	end)

	t.test("I1: never answered: given up with a note; a pass confirmed stays; a player who left is not asked", function()
		local waits, logs = {}, {}
		local player = { Name = "Payer" } :: any
		local always = {}
		for _ = 1, #Entitlements.RETRY_WAITS + 1 do
			table.insert(always, "error")
		end
		local fake = entitlements({ [11] = always, [22] = { true } }, waits, logs)
		fake.load(player)
		expect.truthy(fake.has(player, "autoHatch"))
		expect.falsy(fake.has(player, "powerX2"))
		expect.equal(#waits, #Entitlements.RETRY_WAITS)
		expect.equal(#logs, 1)
		-- Leaving while waiting: the next rounds stop.
		local leaveWaits = {}
		local leaving
		leaving = Entitlements.new(123, {
			ownsPass = function()
				error("down")
			end,
			testPaid = function()
				return false
			end,
			passIds = { powerX2 = 11 },
			wait = function(seconds)
				table.insert(leaveWaits, seconds)
				leaving.forget(player)
			end,
			log = function() end,
		})
		leaving.load(player)
		expect.equal(#leaveWaits, 1)
		local _ = BigNum
	end)
end
