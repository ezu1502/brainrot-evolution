-- Tests for the rankings (Phase 10, step 1): the rules (Shared.rules.Rankings),
-- the best Power and the Robux spent in the data (Shared.rules.Stats) and the
-- server (Server.features.Ranking) with pretend stores.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Ranking = require(server.features.Ranking)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local NumberFormat = require(shared.core.NumberFormat)
	local Balance = require(shared.config.Balance)
	local Rankings = require(shared.rules.Rankings)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local rules = Rankings.default

	-- Rules -------------------------------------------------------------------------

	t.test("Balance's boards are valid: Power, Rebirths and Robux Spent, all time", function()
		expect.equal(Rankings.validate(Balance.rankings), nil)
		local ids = {}
		for _, board in rules.boards() do
			table.insert(ids, `{board.id}:{board.score}:{board.period}`)
		end
		expect.equal(table.concat(ids, ","), "power:bestPower:all,rebirths:rebirths:all,robux:robuxSpent:all")
		expect.truthy(rules.top() >= 1 and rules.top() <= 100)
		local function with(change)
			local config = table.clone(Balance.rankings) :: any
			change(config)
			return Rankings.validate(config)
		end
		expect.truthy(with(function(c)
			c.boards = { { id = "x", score = "trophies" } }
		end) ~= nil)
		expect.truthy(with(function(c)
			c.period = "day"
		end) ~= nil)
		expect.truthy(with(function(c)
			c.top = 101
		end) ~= nil)
		expect.truthy(with(function(c)
			c.boards = { { id = "a", score = "rebirths" }, { id = "a", score = "rebirths" } }
		end) ~= nil)
	end)

	t.test("a Power becomes a whole number that sorts the same, and back to 9 digits", function()
		local values = { BigNum.ZERO, BigNum.fromNumber(1), BigNum.fromNumber(9), BigNum.fromNumber(10), BigNum.fromNumber(999), BigNum.new(1.5, 6), BigNum.new(9.99999999, 6), BigNum.new(1, 7), BigNum.new(3.2, 15), BigNum.new(1, 303) }
		local previous = -1
		for _, value in values do
			local score = Rankings.encodePower(value)
			expect.truthy(score > previous)
			expect.truthy(score % 1 == 0 and score < 2 ^ 53)
			previous = score
			expect.truthy(BigNum.eq(Rankings.decodePower(score), value))
		end
		expect.equal(Rankings.encodePower(BigNum.ZERO), 0)
		-- Beyond the 9th digit it is cut, never rounded up past the next value.
		local precise = BigNum.new(1.234567891234, 20)
		expect.truthy(BigNum.eq(Rankings.decodePower(Rankings.encodePower(precise)), BigNum.new(1.23456789, 20)))
		expect.truthy(BigNum.isZero(Rankings.decodePower(-3)))
		expect.truthy(BigNum.isZero(Rankings.decodePower(0 / 0)))
	end)

	t.test("each board's score and store; a weekly store changes every Monday", function()
		local data = Schema.default(1)
		Stats.setPower(data, BigNum.new(2.5, 9))
		Stats.setPower(data, BigNum.ZERO) -- a Rebirth
		Stats.setRebirths(data, 7)
		Stats.addRobuxSpent(data, 299)
		expect.truthy(BigNum.eq(rules.valueOf("power", rules.scoreOf("power", data)), BigNum.new(2.5, 9)))
		expect.equal(rules.scoreOf("rebirths", data), 7)
		expect.equal(rules.scoreOf("robux", data), 299)
		expect.truthy(BigNum.eq(rules.valueOf("robux", 299), BigNum.fromNumber(299)))
		expect.equal(rules.storeName("power", 1e9), "Rank_power_all")
		local weekly = Rankings.new({ boards = { { id = "power", score = "bestPower", period = "week" } }, period = "all", writeEvery = 60, readEvery = 120, top = 50 })
		local monday = 1765756800 -- 2025-12-15 00:00 UTC, a Monday
		local sunday = monday - 1
		expect.truthy(weekly.storeName("power", monday) ~= weekly.storeName("power", sunday))
		expect.equal(weekly.storeName("power", monday), weekly.storeName("power", monday + 6 * 86400 + 86399))
		expect.truthy(string.find(weekly.storeName("power", monday), "^Rank_power_w%d+$") ~= nil)
	end)

	-- Data ----------------------------------------------------------------------------

	t.test("the best Power only grows; the Robux spent take only whole numbers > 0", function()
		local data = Schema.default(1)
		Stats.setPower(data, BigNum.fromNumber(500))
		Stats.setPower(data, BigNum.fromNumber(200))
		expect.truthy(BigNum.eq(Stats.bestPowerOf(data), BigNum.fromNumber(500)))
		Stats.setPower(data, BigNum.fromNumber(900))
		expect.truthy(BigNum.eq(Stats.bestPowerOf(data), BigNum.fromNumber(900)))
		Stats.addRobuxSpent(data, 99)
		Stats.addRobuxSpent(data, -1)
		Stats.addRobuxSpent(data, 1.5)
		Stats.addRobuxSpent(data, 0 / 0)
		Stats.addRobuxSpent(data, math.huge)
		expect.equal(Stats.robuxSpentOf(data), 99)
		expect.equal(Schema.validate(data), nil)
	end)

	-- Server --------------------------------------------------------------------------

	local A = { Name = "A", UserId = 11 }
	local B = { Name = "B", UserId = 22 }

	local function setup()
		local env = { datas = {}, writes = {}, sent = {}, stats = {}, beats = {}, tops = {}, joined = nil, left = nil, now = 1e9 }
		env.datas[A] = Schema.default(1)
		env.datas[B] = Schema.default(1)
		env.feature = Ranking.new({
			net = {
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function(player)
					return env.datas[player]
				end,
			},
			players = function()
				return { A, B } :: any
			end,
			stores = {
				write = function(store, key, score)
					table.insert(env.writes, `{store}/{key}={score}`)
				end,
				readTop = function(store, count, done)
					env.lastCount = count
					done(env.tops[store])
				end,
			},
			now = function()
				return env.now
			end,
			setStats = function(player, power, rebirths)
				env.stats[player] = `{power}/{rebirths}`
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
			onPlayerJoined = function(callback)
				env.joined = callback
			end,
		})
		env.feature.init()
		env.heartbeat = function(dt)
			for _, beat in env.beats do
				beat(dt)
			end
		end
		return env
	end

	t.test("the Tab shows Power and Rebirths; only scores that changed and are above 0 are written", function()
		local env = setup()
		Stats.setPower(env.datas[A], BigNum.fromNumber(1500))
		Stats.setRebirths(env.datas[A], 3)
		env.feature.tick()
		expect.equal(env.stats[A], `{NumberFormat.short(BigNum.fromNumber(1500))}/3`)
		expect.equal(env.stats[B], "0/0")
		env.feature.writeChanged()
		table.sort(env.writes)
		expect.equal(table.concat(env.writes, ","), `Rank_power_all/11={Rankings.encodePower(BigNum.fromNumber(1500))},Rank_rebirths_all/11=3`)
		-- Nothing changed: nothing written.
		table.clear(env.writes)
		env.feature.tick()
		env.feature.writeChanged()
		expect.equal(#env.writes, 0)
		-- A Rebirth lowers the Power, not the best: only Rebirths is written.
		Stats.setPower(env.datas[A], BigNum.ZERO)
		Stats.setRebirths(env.datas[A], 4)
		env.feature.tick()
		env.feature.writeChanged()
		expect.equal(table.concat(env.writes, ","), "Rank_rebirths_all/11=4")
	end)

	t.test("on the clock: written every writeEvery, and when the player leaves", function()
		local env = setup()
		Stats.addRobuxSpent(env.datas[B], 149)
		env.heartbeat(1)
		expect.equal(#env.writes, 0)
		env.heartbeat(rules.writeEvery())
		expect.equal(table.concat(env.writes, ","), "Rank_robux_all/22=149")
		Stats.addRobuxSpent(env.datas[B], 50)
		env.heartbeat(1)
		env.left(B)
		expect.equal(env.writes[2], "Rank_robux_all/22=199")
	end)

	t.test("the tops are read and sent to everyone; a player who joins gets them", function()
		local env = setup()
		env.tops.Rank_power_all = { { u = 11, n = "A", s = 5 } }
		env.tops.Rank_rebirths_all = { { u = 22, n = "B", s = 9 }, { u = 11, n = "A", s = 4 } }
		-- The first read is at once.
		env.heartbeat(0.1)
		expect.equal(env.lastCount, rules.top())
		local last = env.sent[#env.sent]
		expect.equal(last.name, "Rankings")
		local boards = {}
		for _, board in last.payload.boards do
			boards[board.id] = board.entries
		end
		expect.equal(#boards.power, 1)
		expect.equal(boards.rebirths[1].n, "B")
		expect.equal(#boards.robux, 0) -- nothing read: empty
		-- A store that failed keeps the last top.
		env.tops.Rank_power_all = nil
		env.feature.readBoards()
		expect.equal(#env.feature.tops().power, 1)
		table.clear(env.sent)
		env.joined(A)
		expect.equal(#env.sent, 1)
		expect.equal(env.sent[1].player, A)
	end)
end
