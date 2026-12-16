-- Tests for the daily login and the playtime rewards (Phase 8): the rules
-- (Shared.rules.Rewards), the data (Shared.rules.Stats) and the server
-- (Server.features.Rewarding) with a pretend world and clocks.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Rewarding = require(server.features.Rewarding)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Rewards = require(shared.rules.Rewards)
	local Stages = require(shared.rules.Stages)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local rules = Rewards.default
	local DAY = 86400

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's rewards are valid: 7 login days and the 5, 15 and 60 minute timers", function()
		expect.equal(Rewards.validate(Balance.rewards), nil)
		expect.equal(rules.loginDays(), 7)
		local everys = {}
		for _, timer in rules.timers() do
			table.insert(everys, timer.every)
		end
		expect.equal(table.concat(everys, ","), "300,900,3600")
		expect.truthy(rules.afkSpeed() > 0 and rules.afkSpeed() < 1)
		expect.truthy(Rewards.validateReward({}) ~= nil)
		expect.truthy(Rewards.validateReward({ potions = { { kind = "nope", seconds = 5 } } }) ~= nil)
		expect.equal(Rewards.validateReward({ trophies = 2, potions = { { kind = "luck", seconds = 60 } } }), nil)
	end)

	t.test("a reward's Trophies follow the best Stage's Return Pad", function()
		local stages = Stages.default
		expect.truthy(BigNum.eq(rules.trophiesOf({ trophies = 3 }, 0), BigNum.mul(stages.rewardOf(1, 1), BigNum.fromNumber(3))))
		expect.truthy(BigNum.eq(rules.trophiesOf({ trophies = 2 }, 10), BigNum.mul(stages.rewardOf(10, 1), BigNum.fromNumber(2))))
		expect.truthy(BigNum.isZero(rules.trophiesOf({ potions = { { kind = "luck", seconds = 60 } } }, 10)))
	end)

	t.test("the login: day by day, a missed day starts over, once a day, the cycle repeats", function()
		local section = Schema.default(1).rewards
		local today = 20000
		local offer = rules.login(section, today)
		expect.equal(offer.day, 1)
		expect.falsy(offer.claimed)
		expect.equal(offer.nextAt, (today + 1) * DAY)
		expect.equal(rules.claimLogin(section, today), 1)
		expect.equal(rules.claimLogin(section, today), nil) -- once a day
		expect.truthy(rules.login(section, today).claimed)
		expect.equal(rules.login(section, today).day, 1)
		for day = 2, 7 do
			expect.equal(rules.claimLogin(section, today + day - 1), day)
		end
		expect.equal(rules.claimLogin(section, today + 7), 1) -- the cycle repeats
		expect.equal(rules.claimLogin(section, today + 8), 2)
		expect.equal(rules.login(section, today + 10).day, 1) -- a day missed
		expect.equal(rules.claimLogin(section, today + 10), 1)
		expect.equal(rules.dayOf(today * DAY + DAY - 1), today)
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester" }

	local function setup()
		local env = {
			data = Schema.default(1),
			sent = {},
			sections = {},
			beats = {},
			handlers = {},
			clock = 0,
			now = 20000 * DAY + 3600,
			position = Vector3.new(0, 0, 0),
			afk = {},
		}
		local function copy(value)
			if type(value) ~= "table" then
				return value
			end
			local result = {}
			for k, v in value do
				result[k] = copy(v)
			end
			return result
		end
		env.feature = Rewarding.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return env.data
				end,
				update = function(_player, mutator, sections)
					table.insert(env.sections, table.concat(sections or {}, ","))
					local draft = copy(env.data)
					local ok = pcall(mutator, draft)
					if not ok then
						return false
					end
					env.data = draft
					return true
				end,
			},
			players = function()
				return { PLAYER } :: any
			end,
			positionOf = function()
				return env.position
			end,
			clock = function()
				return env.clock
			end,
			now = function()
				return env.now
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
			setAfk = function(_player, afk)
				table.insert(env.afk, afk)
			end,
		})
		-- Lets `seconds` of play pass, one server count at a time.
		env.play = function(seconds)
			local every = rules.tickEvery()
			for _ = 1, math.floor(seconds / every) do
				env.clock += every
				for _, beat in env.beats do
					beat(every)
				end
			end
		end
		env.feature.init()
		return env
	end

	local function sentNamed(env, name)
		local list = {}
		for _, message in env.sent do
			if message.name == name then
				table.insert(list, message.payload)
			end
		end
		return list
	end

	t.test("claiming the login gives the day's reward once a day; a missed day starts over", function()
		local env = setup()
		Stats.setHighestStageCleared(env.data, 4)
		expect.truthy(env.feature.claimLogin(PLAYER :: any))
		local day1 = rules.loginReward(1)
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), rules.trophiesOf(day1, 4)))
		expect.equal(env.sections[1], "rewards,stats,potions")
		expect.equal(sentNamed(env, "RewardClaimed")[1].source, "login")
		expect.falsy(env.feature.claimLogin(PLAYER :: any)) -- once a day
		env.now += DAY
		expect.truthy(env.feature.claimLogin(PLAYER :: any))
		local day2 = rules.loginReward(2)
		for _, potion in day2.potions or {} do
			expect.equal(Stats.potionSecondsOf(env.data, potion.kind), potion.seconds)
			expect.equal(sentNamed(env, "PotionGranted")[1].kind, potion.kind)
		end
		env.now += 2 * DAY -- a day missed
		expect.truthy(env.feature.claimLogin(PLAYER :: any))
		expect.equal(env.data.rewards.login.next, 2) -- day 1 again, then day 2
	end)

	t.test("the timers run while playing; a ready one waits for its claim and starts over", function()
		local env = setup()
		local first = rules.timers()[1]
		env.play(first.every - rules.tickEvery())
		expect.falsy(env.feature.claimTimer(PLAYER :: any, first.id)) -- not yet
		env.position = Vector3.new(50, 0, 0) -- walking: acting
		env.play(rules.tickEvery())
		expect.equal(Stats.rewardTimerOf(env.data, first.id), first.every)
		env.play(100)
		expect.equal(Stats.rewardTimerOf(env.data, first.id), first.every) -- waits
		expect.truthy(env.feature.claimTimer(PLAYER :: any, first.id))
		expect.equal(Stats.rewardTimerOf(env.data, first.id), 0)
		expect.falsy(env.feature.claimTimer(PLAYER :: any, first.id))
		expect.equal(sentNamed(env, "RewardClaimed")[1].source, first.id)
		expect.falsy(env.feature.claimTimer(PLAYER :: any, "nope"))
	end)

	t.test("the timers are independent: at the hour, all three are ready", function()
		local env = setup()
		for _ = 1, 3600 / rules.tickEvery() do
			env.feature.noteAction(PLAYER :: any)
			env.play(rules.tickEvery())
		end
		for _, timer in rules.timers() do
			expect.truthy(Stats.rewardTimerOf(env.data, timer.id) >= timer.every)
		end
	end)

	t.test("AFK: no action for a while and the timers run slow; acting brings them back", function()
		local env = setup()
		local first = rules.timers()[1]
		env.play(rules.afkAfter() + 2 * rules.tickEvery())
		local before = Stats.rewardTimerOf(env.data, first.id)
		expect.equal(env.afk[#env.afk], true)
		env.data.rewards.timers[first.id] = 0
		env.play(100)
		expect.near(Stats.rewardTimerOf(env.data, first.id), 100 * rules.afkSpeed(), 1e-6)
		env.handlers.ClaimLogin(PLAYER) -- a message of their own is an action...
		env.feature.noteAction(PLAYER :: any) -- (Main calls this for every message)
		env.data.rewards.timers[first.id] = 0
		env.play(100)
		expect.equal(Stats.rewardTimerOf(env.data, first.id), 100)
		expect.equal(env.afk[#env.afk], false)
		expect.truthy(before > 0)
	end)

	t.test("Restore Streak: a lost streak comes back by taking one credit (Phase 9)", function()
		local env = setup()
		local today = rules.dayOf(env.now)
		env.data.rewards.login = { next = 4, last = today - 3 } -- day 3 claimed, then days missed
		expect.truthy(rules.canRestore(env.data.rewards, today))
		expect.falsy(env.feature.restoreStreak(PLAYER :: any)) -- no credit
		Stats.addCredit(env.data, "restoreStreak")
		expect.truthy(env.feature.restoreStreak(PLAYER :: any))
		expect.equal(Stats.creditsOf(env.data, "restoreStreak"), 0)
		expect.equal(rules.login(env.data.rewards, today).day, 4) -- the streak goes on
		expect.falsy(rules.canRestore(env.data.rewards, today))
		-- Nothing to restore: the credit is kept.
		local fresh = setup()
		Stats.addCredit(fresh.data, "restoreStreak")
		expect.falsy(fresh.feature.restoreStreak(PLAYER :: any))
		expect.equal(Stats.creditsOf(fresh.data, "restoreStreak"), 1)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("the remotes go to the feature", function()
		local env = setup()
		env.handlers.ClaimLogin(PLAYER)
		expect.equal(env.data.rewards.login.last, rules.dayOf(env.now))
		local first = rules.timers()[1]
		env.data.rewards.timers[first.id] = first.every
		env.handlers.ClaimPlaytime(PLAYER, first.id)
		expect.equal(Stats.rewardTimerOf(env.data, first.id), 0)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("version 12 data migrates to version 13: the login and timers start fresh", function()
		local v12 = Schema.default(1)
		v12.rewards = nil
		local data = Schema.migrations[12](v12)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.rewards.login.next, 1)
		expect.equal(data.rewards.login.last, -1)
		expect.throws(function()
			Schema.migrations[12](Schema.default(1))
		end)
		local wrong = Schema.default(1)
		wrong.rewards.timers.every5 = -1
		expect.equal(Schema.validate(wrong), "rewards.timers is invalid")
		wrong = Schema.default(1)
		wrong.rewards.login.last = 1.5
		expect.equal(Schema.validate(wrong), "rewards.login is invalid")
	end)
end
