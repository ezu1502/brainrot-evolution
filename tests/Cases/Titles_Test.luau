-- Tests for titles: the rules (Shared.rules.Titles), the titles in the data
-- (Shared.rules.Stats) and the server (Server.features.Titling) with a
-- pretend world. Numbers come from Balance or from rules of the test's own.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Titling = require(server.features.Titling)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Draw = require(shared.rules.Draw)
	local Titles = require(shared.rules.Titles)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Titles.default

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's titles are valid; a rarity's chance is shared by its titles", function()
		expect.equal(Titles.validate(Balance.titles), nil)
		expect.equal(rules.count(), #Balance.titles.list)
		local entries = rules.entries()
		expect.equal(Draw.validate(entries), nil)
		local perRarity = {}
		for _, entry in entries do
			perRarity[entry.rarity] = (perRarity[entry.rarity] or 0) + entry.chance
		end
		for rarity, chance in Balance.titles.chances do
			expect.near(perRarity[rarity], chance, 1e-9)
		end
		expect.equal(rules.list()[1], Balance.titles.list[1].id)
		expect.equal(rules.multiplierOf(rules.list()[1]), Balance.titles.list[1].multiplier)
		expect.throws(function()
			rules.title("nope")
		end)
	end)

	t.test("refuses broken titles", function()
		local function with(change)
			local config = table.clone(Balance.titles)
			config.chances = table.clone(Balance.titles.chances)
			config.list = table.clone(Balance.titles.list)
			change(config)
			return Titles.validate(config)
		end
		expect.truthy(with(function(c) c.price = 0 end) ~= nil)
		expect.truthy(with(function(c) c.autoRollEvery = 0 end) ~= nil)
		expect.truthy(with(function(c) c.chances.shiny = 1 end) ~= nil) -- unknown rarity
		expect.truthy(with(function(c) c.chances.common = 71 end) ~= nil) -- not 100
		expect.truthy(with(function(c) table.insert(c.list, c.list[1]) end) ~= nil) -- twice
		expect.truthy(with(function(c)
			-- A rarity with a chance but no title.
			local kept = {}
			for _, row in c.list do
				if row.rarity ~= "secret" then
					table.insert(kept, row)
				end
			end
			c.list = kept
		end) ~= nil)
	end)

	-- Data ----------------------------------------------------------------------------

	t.test("the equipped title multiplies the click; one no longer in Balance gives nothing", function()
		local data = Schema.default(1)
		local without = Stats.clickGain(data)
		local id = rules.list()[rules.count()]
		Stats.addTitle(data, id)
		expect.truthy(BigNum.eq(Stats.clickGain(data), without)) -- not equipped
		Stats.equipTitle(data, id)
		expect.equal(Stats.titleMultiplierOf(data), rules.multiplierOf(id))
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(without, N(rules.multiplierOf(id)))))
		expect.equal(Schema.validate(data), nil)
		Stats.addTitle(data, "gone")
		Stats.equipTitle(data, "gone")
		expect.equal(Stats.titleMultiplierOf(data), 1)
		expect.throws(function()
			Stats.equipTitle(data, "never")
		end)
		expect.equal(Stats.titleLuckOf(data), 1)
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester", DisplayName = "Ezu" }
	local OTHER = { Name = "Other", DisplayName = "Other" }

	local function setup(trophies, options)
		options = options or {}
		local env = {
			data = Schema.default(1),
			otherData = Schema.default(2),
			ready = true,
			sent = {},
			handlers = {},
			roll = options.roll or 0,
			sections = {},
			looks = {},
			beats = {},
		}
		Stats.setTrophies(env.data, trophies or BigNum.ZERO)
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
		env.feature = Titling.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function(player)
					if not env.ready then
						return nil
					end
					return if player == OTHER then env.otherData else env.data
				end,
				update = function(_player, mutator, sections)
					if not env.ready then
						return false
					end
					table.insert(env.sections, table.concat(sections or {}, ","))
					-- A copy, so a refused update changes nothing.
					local draft = copy(env.data)
					mutator(draft)
					env.data = draft
					return true
				end,
			},
			random = function()
				return env.roll
			end,
			players = function()
				return { PLAYER, OTHER } :: any
			end,
			nameOf = function(player)
				return player.DisplayName
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
			setTitle = function(player, id)
				env.looks[player] = id
			end,
		})
		env.heartbeat = function(dt)
			for _, beat in env.beats do
				beat(dt)
			end
		end
		env.feature.init()
		return env
	end

	local function sentTo(env, name, player)
		local list = {}
		for _, message in env.sent do
			if message.name == name and message.player == player then
				table.insert(list, message.payload)
			end
		end
		return list
	end

	-- The roll that lands in the middle of the first title of a rarity.
	local function rollFor(rarity)
		local reached = 0
		for _, entry in Draw.chances(rules.entries(), 1) do
			if entry.rarity == rarity then
				return (reached + entry.chance / 2) / 100, entry.id
			end
			reached += entry.chance
		end
		error(`no {rarity} title`)
	end

	local price = rules.rollPrice()
	local first = rules.list()[1]

	t.test("a roll takes its price, adds the title drawn and equips the first one", function()
		local env = setup(BigNum.add(price, N(3)))
		expect.truthy(env.feature.roll(PLAYER :: any))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), N(3)))
		expect.truthy(Stats.ownsTitle(env.data, first)) -- roll 0: the first entry
		expect.equal(Stats.equippedTitleOf(env.data), first)
		local rolled = sentTo(env, "TitleRolled", PLAYER)[1]
		expect.equal(rolled.id, first)
		expect.equal(rolled.rarity, rules.title(first).rarity)
		expect.equal(rolled.new, true)
		expect.equal(rolled.best, true) -- the first is the best so far
		expect.equal(env.sections[1], "titles,stats")
		expect.equal(#sentTo(env, "LuckyRoll", OTHER), 0) -- not a Mythic
	end)

	t.test("no duplicates: a title already owned only spends the roll", function()
		local env = setup(BigNum.mul(price, N(2)))
		env.feature.roll(PLAYER :: any)
		local before = table.clone(Stats.titlesOf(env.data))
		expect.truthy(env.feature.roll(PLAYER :: any))
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
		expect.equal(sentTo(env, "TitleRolled", PLAYER)[2].new, false)
		expect.equal(sentTo(env, "TitleRolled", PLAYER)[2].best, false)
		local count = 0
		for id in Stats.titlesOf(env.data) do
			expect.truthy(before[id])
			count += 1
		end
		expect.equal(count, 1)
	end)

	t.test("a new title better than every title owned is equipped at once", function()
		local env = setup(BigNum.new(1, 30))
		env.feature.roll(PLAYER :: any)
		local roll, rare = rollFor("rare")
		env.roll = roll
		env.feature.roll(PLAYER :: any)
		expect.equal(Stats.equippedTitleOf(env.data), rare)
	end)

	t.test("a weaker title chosen by hand stays until one beats the best owned", function()
		local env = setup(BigNum.new(1, 30))
		local _, legendary = rollFor("legendary")
		Stats.addTitle(env.data, legendary)
		Stats.addTitle(env.data, first)
		Stats.equipTitle(env.data, first) -- the player's choice
		env.roll = rollFor("rare") -- better than the one worn, not than the best
		env.feature.roll(PLAYER :: any)
		expect.equal(Stats.equippedTitleOf(env.data), first)
		local rolled = sentTo(env, "TitleRolled", PLAYER)
		expect.equal(rolled[#rolled].new, true)
		expect.equal(rolled[#rolled].best, false) -- no banner for it
		local roll, mythic = rollFor("mythic")
		env.roll = roll
		env.feature.roll(PLAYER :: any)
		expect.equal(Stats.equippedTitleOf(env.data), mythic)
	end)

	t.test("no roll without the Trophies or the data", function()
		local env = setup(BigNum.sub(price, N(1)))
		expect.falsy(env.feature.roll(PLAYER :: any))
		expect.equal(#env.sections, 0)
		env.ready = false
		Stats.setTrophies(env.data, BigNum.new(1, 30))
		expect.falsy(env.feature.roll(PLAYER :: any))
	end)

	t.test("a new Mythic is announced with its name; a Secret without; not again; settings can turn it off", function()
		local mythicAt, mythic = rollFor("mythic")
		local env = setup(BigNum.new(1, 30), { roll = mythicAt })
		env.feature.roll(PLAYER :: any)
		local told = sentTo(env, "LuckyRoll", OTHER)[1]
		expect.equal(told.name, "Ezu")
		expect.equal(told.kind, "title")
		expect.equal(told.rarity, "mythic")
		expect.equal(told.item, mythic)
		env.feature.roll(PLAYER :: any) -- the same one again: no news
		expect.equal(#sentTo(env, "LuckyRoll", OTHER), 1)
		env.roll = rollFor("secret")
		env.otherData.settings.announcements = false
		env.feature.roll(PLAYER :: any)
		expect.equal(#sentTo(env, "LuckyRoll", OTHER), 1) -- turned off
		local mine = sentTo(env, "LuckyRoll", PLAYER)
		expect.equal(mine[#mine].rarity, "secret")
		expect.equal(mine[#mine].item, nil) -- a Secret stays secret
	end)

	t.test("equip only an owned title; unequip shows none", function()
		local env = setup()
		local a, b = rules.list()[1], rules.list()[2]
		Stats.addTitle(env.data, a)
		expect.falsy(env.feature.equip(PLAYER :: any, b)) -- not owned
		expect.falsy(env.feature.equip(PLAYER :: any, "nope"))
		expect.truthy(env.feature.equip(PLAYER :: any, a))
		expect.equal(Stats.equippedTitleOf(env.data), a)
		expect.equal(env.sections[#env.sections], "titles")
		expect.truthy(env.feature.unequip(PLAYER :: any))
		expect.equal(Stats.equippedTitleOf(env.data), nil)
		expect.falsy(env.feature.unequip(PLAYER :: any))
		-- One no longer in Balance cannot be equipped again.
		Stats.addTitle(env.data, "gone")
		expect.falsy(env.feature.equip(PLAYER :: any, "gone"))
	end)

	t.test("Auto Roll rolls once per beat and stops when the Trophies run out", function()
		local env = setup(BigNum.mul(price, N(2)))
		expect.truthy(env.feature.setAutoRoll(PLAYER :: any, true))
		expect.equal(sentTo(env, "AutoRollState", PLAYER)[1].on, true)
		env.heartbeat(Balance.titles.autoRollEvery / 2)
		expect.equal(#sentTo(env, "TitleRolled", PLAYER), 0) -- not yet
		env.heartbeat(Balance.titles.autoRollEvery / 2)
		env.heartbeat(Balance.titles.autoRollEvery)
		expect.equal(#sentTo(env, "TitleRolled", PLAYER), 2)
		env.heartbeat(Balance.titles.autoRollEvery) -- no Trophies left: stops
		expect.falsy(env.feature.autoRollOf(PLAYER :: any))
		local states = sentTo(env, "AutoRollState", PLAYER)
		expect.equal(states[#states].on, false)
	end)

	t.test("Auto Roll: off by asking, when leaving, and only a true or false", function()
		local env = setup(BigNum.new(1, 30))
		expect.falsy(env.feature.setAutoRoll(PLAYER :: any, "yes" :: any))
		env.feature.setAutoRoll(PLAYER :: any, true)
		expect.truthy(env.feature.setAutoRoll(PLAYER :: any, false))
		expect.falsy(env.feature.autoRollOf(PLAYER :: any))
		env.feature.setAutoRoll(PLAYER :: any, true)
		env.left(PLAYER)
		expect.falsy(env.feature.autoRollOf(PLAYER :: any))
		env.ready = false
		expect.falsy(env.feature.setAutoRoll(PLAYER :: any, true)) -- no data yet
	end)

	t.test("the equipped title is published for everyone to draw", function()
		local env = setup()
		Stats.addTitle(env.data, first)
		Stats.equipTitle(env.data, first)
		env.heartbeat(Titling.LOOK_EVERY)
		expect.equal(env.looks[PLAYER], first)
		Stats.equipTitle(env.data, nil)
		expect.equal(env.feature.lookOf(env.data), "")
		Stats.addTitle(env.data, "gone")
		Stats.equipTitle(env.data, "gone")
		expect.equal(env.feature.lookOf(env.data), "")
	end)

	t.test("the remotes go to the feature", function()
		local env = setup(BigNum.new(1, 30))
		env.handlers.RollTitle(PLAYER)
		expect.truthy(Stats.ownsTitle(env.data, first))
		env.handlers.TitleUnequip(PLAYER)
		expect.equal(Stats.equippedTitleOf(env.data), nil)
		env.handlers.TitleEquip(PLAYER, first)
		expect.equal(Stats.equippedTitleOf(env.data), first)
		env.handlers.SetAutoRoll(PLAYER, true)
		expect.truthy(env.feature.autoRollOf(PLAYER :: any))
		env.handlers.SetAutoRoll(PLAYER, false)
		expect.falsy(env.feature.autoRollOf(PLAYER :: any))
	end)
end
