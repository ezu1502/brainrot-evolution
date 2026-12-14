-- Tests for potions (Phase 8): the rules (Shared.rules.Potions), the
-- potions in the data (Shared.rules.Stats) and the server
-- (Server.features.Boosting) with a pretend world.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Boosting = require(server.features.Boosting)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Potions = require(shared.rules.Potions)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Potions.default

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's potions are valid: power, trophy and luck", function()
		expect.equal(Potions.validate(Balance.potions), nil)
		for _, kind in { "power", "trophy", "luck" } do
			expect.truthy(rules.has(kind))
			expect.truthy(rules.factorOf(kind) >= 1)
		end
		expect.truthy(Potions.validate({ tickEvery = 5, kinds = { { id = "x", factor = 0.5 } } }) ~= nil)
		expect.truthy(Potions.validate({ tickEvery = 0, kinds = { { id = "x", factor = 2 } } }) ~= nil)
		expect.truthy(Potions.validate({ tickEvery = 5, kinds = { { id = "x", factor = 2 }, { id = "x", factor = 2 } } }) ~= nil)
		expect.throws(function()
			rules.factorOf("nope")
		end)
	end)

	-- Data ----------------------------------------------------------------------------

	t.test("the same potion adds time, never its effect", function()
		local data = Schema.default(1)
		expect.equal(Stats.potionFactorOf(data, "power"), 1)
		Stats.addPotion(data, "power", 300)
		Stats.addPotion(data, "power", 600)
		expect.equal(Stats.potionSecondsOf(data, "power"), 900)
		expect.equal(Stats.potionFactorOf(data, "power"), rules.factorOf("power"))
		expect.equal(Schema.validate(data), nil)
		expect.throws(function()
			Stats.addPotion(data, "nope", 10)
		end)
		expect.throws(function()
			Stats.addPotion(data, "power", 0)
		end)
	end)

	t.test("each potion boosts its own thing while active", function()
		local data = Schema.default(1)
		local click = Stats.clickGain(data)
		local trophies = Stats.trophyRewardOf(data, N(100))
		local petLuck, titleLuck = Stats.petLuckOf(data), Stats.titleLuckOf(data)
		Stats.addPotion(data, "power", 60)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(click, N(rules.factorOf("power")))))
		expect.truthy(BigNum.eq(Stats.trophyRewardOf(data, N(100)), trophies)) -- not the trophy one
		Stats.addPotion(data, "trophy", 60)
		expect.truthy(BigNum.eq(Stats.trophyRewardOf(data, N(100)), Stats.withTrophyBonus(N(100), rules.factorOf("trophy"))))
		expect.equal(Stats.trophyBonusOf(data), rules.factorOf("trophy"))
		Stats.addPotion(data, "luck", 60)
		expect.equal(Stats.petLuckOf(data), petLuck * rules.factorOf("luck"))
		expect.equal(Stats.titleLuckOf(data), titleLuck * rules.factorOf("luck"))
		-- Run out: back to normal. One no longer in Balance does nothing.
		data.potions = { gone = 30 }
		expect.truthy(BigNum.eq(Stats.clickGain(data), click))
		expect.equal(Stats.petLuckOf(data), petLuck)
		expect.equal(Schema.validate(data), nil)
	end)

	t.test("version 11 data migrates to version 12: no potions yet; malformed ones are refused", function()
		local v11 = Schema.default(1)
		v11.potions = nil
		local data = Schema.migrations[11](v11)
		expect.equal(Schema.validate(data), nil)
		expect.equal(next(data.potions), nil)
		expect.throws(function()
			Schema.migrations[11](Schema.default(1))
		end)
		for _, bad in { { power = -1 }, { power = "5" }, { power = 0 / 0 }, { [1] = 5 } } do
			local wrong = Schema.default(1)
			wrong.potions = bad
			expect.equal(Schema.validate(wrong), "potions is invalid")
		end
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester" }
	local OTHER = { Name = "Other" }

	local function setup()
		local env = {
			data = { [PLAYER] = Schema.default(1), [OTHER] = Schema.default(2) },
			sent = {},
			sections = {},
			beats = {},
			ready = true,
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
		env.feature = Boosting.new({
			net = {
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function(player)
					return if env.ready then env.data[player] else nil
				end,
				update = function(player, mutator, sections)
					if not env.ready then
						return false
					end
					table.insert(env.sections, { player = player, sections = table.concat(sections or {}, ",") })
					local draft = copy(env.data[player])
					mutator(draft)
					env.data[player] = draft
					return true
				end,
			},
			players = function()
				return { PLAYER, OTHER } :: any
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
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

	t.test("granting adds the time, changes only the potions and tells the client", function()
		local env = setup()
		expect.truthy(env.feature.grant(PLAYER :: any, "luck", 300))
		expect.truthy(env.feature.grant(PLAYER :: any, "luck", 120))
		expect.equal(Stats.potionSecondsOf(env.data[PLAYER], "luck"), 420)
		expect.equal(env.sections[1].sections, "potions")
		local told = env.sent[2]
		expect.equal(told.name, "PotionGranted")
		expect.equal(told.payload.kind, "luck")
		expect.equal(told.payload.seconds, 120)
		expect.equal(told.payload.left, 420)
		expect.falsy(env.feature.grant(PLAYER :: any, "nope", 60))
		expect.falsy(env.feature.grant(PLAYER :: any, "luck", 0))
		expect.falsy(env.feature.grant(PLAYER :: any, "luck", math.huge))
		env.ready = false
		expect.falsy(env.feature.grant(PLAYER :: any, "luck", 60))
	end)

	t.test("time runs out while playing; players with no potion are left alone", function()
		local env = setup()
		env.feature.grant(PLAYER :: any, "power", 12)
		env.feature.grant(PLAYER :: any, "trophy", 100)
		table.clear(env.sections)
		local every = rules.tickEvery()
		env.heartbeat(every)
		expect.equal(Stats.potionSecondsOf(env.data[PLAYER], "power"), 12 - every)
		expect.equal(#env.sections, 1) -- OTHER has none: no change for them
		expect.equal(env.sections[1].player, PLAYER)
		env.heartbeat(every)
		env.heartbeat(every)
		expect.equal(Stats.potionSecondsOf(env.data[PLAYER], "power"), 0)
		expect.equal(env.data[PLAYER].potions.power, nil) -- no entry left behind
		expect.equal(Stats.potionSecondsOf(env.data[PLAYER], "trophy"), 100 - 3 * every)
		expect.equal(Schema.validate(env.data[PLAYER]), nil)
	end)
end
