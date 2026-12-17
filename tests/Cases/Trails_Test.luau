-- Tests for trails: the rules (Shared.rules.Trails), the trails in the data
-- (Shared.rules.Stats) and the server (Server.features.Trailing) with a
-- pretend world. Numbers come from Balance or from rules of the test's own.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Trailing = require(server.features.Trailing)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Stages = require(shared.rules.Stages)
	local Trails = require(shared.rules.Trails)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Trails.default
	local first, second, special
	for _, id in rules.list() do
		if rules.trail(id).special then
			special = special or id
		elseif first == nil then
			first = id
		elseif second == nil then
			second = id
		end
	end

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's trails are valid: a ladder with prices from the Stage rewards", function()
		expect.equal(Trails.validate(Balance.trails), nil)
		expect.equal(#rules.list(), #Balance.trails.list)
		local row = Balance.trails.list[1]
		expect.truthy(BigNum.eq(rules.priceOf(row.id), Stages.default.rewardOf(row.price, 1)))
		-- Each step of the ladder is worth more and costs more.
		local previous = nil
		for _, id in rules.list() do
			if rules.forSale(id) then
				if previous then
					expect.truthy(rules.multiplierOf(id) > rules.multiplierOf(previous))
					expect.truthy(BigNum.gt(rules.priceOf(id), rules.priceOf(previous)))
				end
				previous = id
			end
		end
	end)

	t.test("a special trail is not sold; broken rows are refused", function()
		expect.truthy(special ~= nil)
		expect.falsy(rules.forSale(special))
		expect.throws(function()
			rules.priceOf(special)
		end)
		local function with(row)
			return Trails.validate({ list = { row } })
		end
		expect.equal(with({ id = "a", world = 1, price = 7, multiplier = 1.2, titleLuck = 1 }), nil)
		expect.truthy(with({ id = "a", world = 1, price = 7, multiplier = 1.2, titleLuck = 0.9 }) ~= nil)
		expect.truthy(with({ id = "a", price = 7, multiplier = 1.2, titleLuck = 1 }) ~= nil) -- no world
		expect.truthy(with({ id = "a", world = 1, multiplier = 1.2, titleLuck = 1 }) ~= nil) -- no price
		expect.truthy(with({ id = "a", special = true, price = 7, multiplier = 2, titleLuck = 1 }) ~= nil)
		expect.equal(with({ id = "a", special = true, multiplier = 2, titleLuck = 1 }), nil)
		expect.truthy(Trails.validate({ list = { { id = "a", world = 1, price = 7, multiplier = 1, titleLuck = 1 }, { id = "a", world = 1, price = 7, multiplier = 1, titleLuck = 1 } } }) ~= nil)
	end)

	t.test("the exclusive trails: a Game Pass each, Power only (no paid Luck)", function()
		local Products = require(shared.config.Products)
		local paid = rules.paidTrails()
		expect.truthy(#paid > 0)
		for _, id in paid do
			local pass = rules.passOf(id)
			expect.truthy(pass ~= nil and (Products.passes :: any)[pass] ~= nil)
			expect.equal(rules.titleLuckOf(id), 1)
			expect.falsy(rules.forSale(id)) -- never for Trophies
		end
		expect.equal(rules.passOf(first), nil)
		local function with(row)
			return Trails.validate({ list = { row } })
		end
		expect.equal(with({ id = "a", special = true, pass = "p", multiplier = 5, titleLuck = 1 }), nil)
		expect.truthy(with({ id = "a", special = true, pass = "p", multiplier = 5, titleLuck = 1.5 }) ~= nil) -- paid Luck
		expect.truthy(with({ id = "a", world = 1, price = 7, pass = "p", multiplier = 5, titleLuck = 1 }) ~= nil) -- not special
	end)

	-- Data ----------------------------------------------------------------------------

	t.test("the worn trail multiplies the click and the Title Luck", function()
		local data = Schema.default(1)
		local without = Stats.clickGain(data)
		Stats.addTrail(data, first)
		expect.truthy(BigNum.eq(Stats.clickGain(data), without)) -- not worn
		expect.equal(Stats.titleLuckOf(data), 1)
		Stats.equipTrail(data, first)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(without, N(rules.multiplierOf(first)))))
		expect.equal(Stats.titleLuckOf(data), rules.titleLuckOf(first))
		expect.equal(Schema.validate(data), nil)
		-- One no longer in Balance gives nothing.
		Stats.addTrail(data, "gone")
		Stats.equipTrail(data, "gone")
		expect.equal(Stats.trailMultiplierOf(data), 1)
		expect.equal(Stats.titleLuckOf(data), 1)
		expect.throws(function()
			Stats.equipTrail(data, "never")
		end)
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester", DisplayName = "Ezu" }

	local function setup(trophies)
		local env = {
			data = Schema.default(1),
			ready = true,
			sent = {},
			handlers = {},
			sections = {},
			looks = {},
			beats = {},
			passes = {},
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
		env.feature = Trailing.new({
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
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator, sections)
					if not env.ready then
						return false
					end
					table.insert(env.sections, table.concat(sections or {}, ","))
					local draft = copy(env.data)
					mutator(draft)
					env.data = draft
					return true
				end,
			},
			players = function()
				return { PLAYER } :: any
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
			end,
			setTrail = function(player, id)
				env.looks[player] = id
			end,
			ownsPass = function(_player, key)
				return env.passes[key] == true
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

	t.test("buying takes the price, adds the trail and wears it", function()
		local price = rules.priceOf(first)
		local env = setup(BigNum.add(price, N(5)))
		expect.truthy(env.feature.buy(PLAYER :: any, first))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), N(5)))
		expect.truthy(Stats.ownsTrail(env.data, first))
		expect.equal(Stats.equippedTrailOf(env.data), first)
		expect.equal(env.sections[1], "trails,stats")
		expect.equal(env.sent[1].name, "TrailUnlocked")
		expect.equal(env.sent[1].payload.id, first)
	end)

	t.test("any order: a later trail can be bought first, and is worn", function()
		local env = setup(BigNum.new(1, 30))
		expect.truthy(env.feature.buy(PLAYER :: any, second))
		expect.truthy(env.feature.buy(PLAYER :: any, first))
		expect.equal(Stats.equippedTrailOf(env.data), first) -- the one just bought
	end)

	t.test("no buying twice, without the Trophies, a special trail or an unknown one", function()
		local env = setup(BigNum.sub(rules.priceOf(first), N(1)))
		expect.falsy(env.feature.buy(PLAYER :: any, first))
		Stats.setTrophies(env.data, BigNum.new(1, 30))
		expect.truthy(env.feature.buy(PLAYER :: any, first))
		local after = Stats.trophiesOf(env.data)
		expect.falsy(env.feature.buy(PLAYER :: any, first)) -- owned
		expect.falsy(env.feature.buy(PLAYER :: any, special)) -- never sold
		expect.falsy(env.feature.buy(PLAYER :: any, "nope"))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), after))
		env.ready = false
		expect.falsy(env.feature.buy(PLAYER :: any, second))
	end)

	t.test("wear only an owned trail; unequip wears none", function()
		local env = setup()
		Stats.addTrail(env.data, first)
		expect.falsy(env.feature.equip(PLAYER :: any, second))
		expect.truthy(env.feature.equip(PLAYER :: any, first))
		expect.equal(env.sections[#env.sections], "trails")
		expect.truthy(env.feature.unequip(PLAYER :: any))
		expect.equal(Stats.equippedTrailOf(env.data), nil)
		expect.falsy(env.feature.unequip(PLAYER :: any))
		-- A special trail, once owned, can be worn.
		Stats.addTrail(env.data, special)
		expect.truthy(env.feature.equip(PLAYER :: any, special))
	end)

	t.test("the worn trail is published for everyone to draw", function()
		local env = setup()
		Stats.addTrail(env.data, first)
		Stats.equipTrail(env.data, first)
		env.heartbeat(Trailing.LOOK_EVERY)
		expect.equal(env.looks[PLAYER], first)
		Stats.equipTrail(env.data, nil)
		expect.equal(env.feature.lookOf(env.data), "")
	end)

	t.test("an exclusive trail is given and worn once its Game Pass is owned", function()
		local env = setup()
		local id = rules.paidTrails()[1]
		local pass = rules.passOf(id) :: string
		env.heartbeat(Trailing.LOOK_EVERY)
		expect.falsy(Stats.ownsTrail(env.data, id))
		env.passes[pass] = true
		env.heartbeat(Trailing.LOOK_EVERY)
		expect.truthy(Stats.ownsTrail(env.data, id))
		expect.equal(Stats.equippedTrailOf(env.data), id)
		expect.equal(env.sections[#env.sections], "trails")
		expect.equal(env.sent[#env.sent].name, "TrailUnlocked")
		expect.equal(env.sent[#env.sent].payload.id, id)
		expect.equal(env.looks[PLAYER], id)
		-- Given once: another trail worn later stays worn.
		Stats.addTrail(env.data, first)
		Stats.equipTrail(env.data, first)
		local updates = #env.sections
		env.heartbeat(Trailing.LOOK_EVERY)
		expect.equal(#env.sections, updates)
		expect.equal(Stats.equippedTrailOf(env.data), first)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("the remotes go to the feature", function()
		local env = setup(BigNum.new(1, 30))
		env.handlers.BuyTrail(PLAYER, first)
		expect.truthy(Stats.ownsTrail(env.data, first))
		env.handlers.TrailUnequip(PLAYER)
		expect.equal(Stats.equippedTrailOf(env.data), nil)
		env.handlers.TrailEquip(PLAYER, first)
		expect.equal(Stats.equippedTrailOf(env.data), first)
	end)
end
