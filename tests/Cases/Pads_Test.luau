-- Tests for the Training Pads: the shared rules (Shared.rules.Pads), the
-- click with a pad, the server feature that finds the active pad (with a
-- pretend world) and the reading of real pad models.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local ServerStorage = game:GetService("ServerStorage")
	local TrainingPads = require(server.features.TrainingPads)
	local WorldPads = require(server.platform.WorldPads)
	local Click = require(server.features.Click)
	local AutoClick = require(server.features.AutoClick)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Pads = require(shared.rules.Pads)
	local Stats = require(shared.rules.Stats)
	local Fixture = require(ServerStorage.UnitTest.Fixtures.TrainingPads)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Pads.default

	local function expectBig(actual, expected)
		if not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {BigNum.serialize(actual)}`, 2)
		end
	end

	-- Rules -------------------------------------------------------------------

	t.test("the table is the approved one", function()
		local approved = {
			{ 2, 3 }, { 5, 6 }, { 10, 15 }, { 20, 40 }, { 35, 120 }, { 50, 400 },
			{ 75, 1500 }, { 100, 6000 }, { 150, 25000 }, { 250, 100000 }, { 350, 350000 }, { 500, 1000000 },
		}
		expect.equal(#Balance.trainingPads, #approved)
		expect.equal(rules.count, 12)
		for index, row in approved do
			expect.equal(rules.requiredRebirths(index), row[1])
			expectBig(rules.multiplierFor(index, row[1]), N(row[2]))
		end
	end)

	t.test("a pad counts only with its Rebirths; no pad or an unknown one is x1", function()
		expect.falsy(rules.isUnlocked(1, 1))
		expect.truthy(rules.isUnlocked(1, 2))
		expectBig(rules.multiplierFor(1, 1), N(1))
		expectBig(rules.multiplierFor(1, 2), N(3))
		expectBig(rules.multiplierFor(nil, 1000), N(1))
		expectBig(rules.multiplierFor(13, 1000), N(1))
		expectBig(rules.multiplierFor(0, 1000), N(1))
		expect.equal(rules.requiredRebirths(13), nil)
	end)

	t.test("refuses a list with a typo", function()
		for _, list in {
			{},
			{ { rebirths = -1, multiplier = 3 } },
			{ { rebirths = 2.5, multiplier = 3 } },
			{ { rebirths = 2, multiplier = 1 } },
			{ { rebirths = 2, multiplier = math.huge } },
			{ { rebirths = 5, multiplier = 3 }, { rebirths = 2, multiplier = 6 } },
			{ { rebirths = 2, multiplier = 6 }, { rebirths = 5, multiplier = 3 } },
		} do
			expect.truthy(Pads.validate(list) ~= nil)
			expect.throws(function()
				Pads.new(list)
			end)
		end
		expect.equal(Pads.validate(Balance.trainingPads), nil)
	end)

	t.test("inside the zone box, rotated or not", function()
		local size = Vector3.new(16, 10, 16)
		local zone = CFrame.new(100, 5, -20)
		expect.truthy(Pads.contains(zone, size, Vector3.new(100, 3, -20)))
		expect.truthy(Pads.contains(zone, size, Vector3.new(108, 10, -12))) -- a corner
		expect.falsy(Pads.contains(zone, size, Vector3.new(108.1, 3, -20)))
		expect.falsy(Pads.contains(zone, size, Vector3.new(100, 10.1, -20))) -- above
		-- Turned 45 degrees: the old corner is outside, a point towards the new
		-- corner (11 studs along X) is inside.
		local turned = zone * CFrame.Angles(0, math.rad(45), 0)
		expect.falsy(Pads.contains(turned, size, Vector3.new(107.9, 3, -12.1)))
		expect.truthy(Pads.contains(turned, size, Vector3.new(111, 3, -20)))
	end)

	t.test("click = base x Rebirth x Pad", function()
		local data = Schema.default(1)
		Stats.setRebirths(data, 3) -- x4
		expectBig(Stats.clickGain(data), N(4))
		expectBig(Stats.clickGain(data, 1), N(12)) -- pad 1, 3x
		expectBig(Stats.clickGain(data, 2), N(4)) -- pad 2 needs 5 Rebirths
		Stats.setRebirths(data, 500) -- x501 and every pad
		expectBig(Stats.clickMultiplier(data, 12), BigNum.mul(N(501), N(1000000)))
	end)

	-- The server feature ------------------------------------------------------

	local function zone(index, x)
		return { index = index, zone = CFrame.new(x, 5, 0), size = Vector3.new(16, 10, 16) }
	end

	local PLAYER = { Name = "Tester" }

	local function setup(rebirths)
		local env = {
			data = Schema.default(1),
			ready = true,
			position = Vector3.new(500, 3, 0),
			zones = { zone(1, 0), zone(2, 30), zone(3, 60) },
			players = { PLAYER },
			sent = {},
		}
		Stats.setRebirths(env.data, rebirths or 3)
		env.feature = TrainingPads.new({
			net = {
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, pad = payload.pad })
				end,
			},
			playerData = {
				get = function()
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator)
					if not env.ready then
						return false
					end
					mutator(env.data)
					return true
				end,
			},
			pads = function()
				return env.zones
			end,
			players = function()
				return env.players
			end,
			positionOf = function()
				return env.position
			end,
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

	local function moveTo(env, x)
		env.position = Vector3.new(x, 3, 0)
		env.feature.check()
	end

	t.test("stepping on and off a pad turns it on and off, telling only changes", function()
		local env = setup()
		moveTo(env, 500)
		expect.equal(env.feature.activeOf(PLAYER), nil)
		expect.equal(#env.sent, 0)
		moveTo(env, 2)
		moveTo(env, 3)
		expect.equal(env.feature.activeOf(PLAYER), 1)
		expect.equal(#env.sent, 1)
		expect.equal(env.sent[1].name, "PadState")
		expect.equal(env.sent[1].pad, 1)
		moveTo(env, 500)
		expect.equal(env.feature.activeOf(PLAYER), nil)
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].pad, nil)
	end)

	t.test("a locked pad gives nothing until the Rebirths are there", function()
		local env = setup(3)
		moveTo(env, 30) -- pad 2 needs 5
		expect.equal(env.feature.activeOf(PLAYER), nil)
		Stats.setRebirths(env.data, 5)
		env.feature.check() -- still standing there
		expect.equal(env.feature.activeOf(PLAYER), 2)
	end)

	t.test("where pads overlap, the best unlocked one counts", function()
		local env = setup(3)
		env.zones = { zone(2, 0), zone(1, 0), zone(3, 0) }
		moveTo(env, 0)
		expect.equal(env.feature.activeOf(PLAYER), 1)
		Stats.setRebirths(env.data, 10)
		env.feature.check()
		expect.equal(env.feature.activeOf(PLAYER), 3)
	end)

	t.test("no data, no living character or leaving: no pad", function()
		local env = setup()
		moveTo(env, 0)
		env.ready = false
		env.feature.check()
		expect.equal(env.feature.activeOf(PLAYER), nil)
		env.ready = true
		env.feature.check()
		env.position = nil
		env.feature.check()
		expect.equal(env.feature.activeOf(PLAYER), nil)
		moveTo(env, 0)
		env.left(PLAYER)
		expect.equal(env.feature.activeOf(PLAYER), nil)
	end)

	local function run(env, seconds)
		for _ = 1, seconds * 64 do
			env.feature.step(1 / 64)
		end
	end

	t.test("standing on a pad gives 3 clicks a second by itself", function()
		expect.equal(Balance.padPassive.perSecond, 3)
		local env = setup(3) -- x4, pad 1 makes it x12
		run(env, 2)
		expectBig(Stats.powerOf(env.data), N(0)) -- not on a pad
		moveTo(env, 0)
		run(env, 2)
		expectBig(Stats.powerOf(env.data), N(72))
		moveTo(env, 30) -- locked pad 2
		run(env, 2)
		expectBig(Stats.powerOf(env.data), N(72))
		moveTo(env, 0)
		env.ready = false -- paused: lost, never credited later
		run(env, 2)
		env.ready = true
		run(env, 1)
		expectBig(Stats.powerOf(env.data), N(108))
		env.left(PLAYER)
		run(env, 2)
		expectBig(Stats.powerOf(env.data), N(108))
	end)

	t.test("looks about 10 times a second", function()
		local env = setup()
		local checks = 0
		env.feature = nil
		local feature = TrainingPads.new({
			net = { send = function() end },
			playerData = { get = function() return nil end },
			pads = function()
				checks += 1
				return {}
			end,
			players = function() return {} end,
			positionOf = function() return nil end,
			onHeartbeat = function(callback) env.heartbeat = callback end,
			onPlayerLeft = function() end,
		})
		feature.start()
		for _ = 1, 128 do -- 2 s of 1/64 s frames
			env.heartbeat(1 / 64)
		end
		expect.truthy(checks >= 19 and checks <= 20)
		env.heartbeat(30) -- a stall is one check, not 300
		expect.truthy(checks <= 21)
	end)

	-- Clicks ------------------------------------------------------------------

	local function fakeData()
		local env = { data = Schema.default(1) }
		Stats.setRebirths(env.data, 3)
		env.playerData = {
			update = function(_player, mutator)
				mutator(env.data)
				return true
			end,
		}
		return env
	end

	t.test("hand clicks and auto clicks use the active pad", function()
		local env = fakeData()
		local pad = 1
		local function activePad()
			return pad
		end
		local net = { on = function() end, send = function() end }
		local click = Click.new({ net = net, playerData = env.playerData, activePad = activePad })
		click.click(PLAYER)
		expectBig(Stats.powerOf(env.data), N(12))
		pad = nil
		click.click(PLAYER)
		expectBig(Stats.powerOf(env.data), N(16))

		pad = 1
		local auto = AutoClick.new({
			net = net,
			playerData = env.playerData,
			entitlements = { has = function() return true end },
			onHeartbeat = function() end,
			onPlayerLeft = function() end,
			activePad = activePad,
		})
		auto.setMode(PLAYER, "free")
		auto.step(1) -- 4 clicks of 12
		expectBig(Stats.powerOf(env.data), N(64))
	end)

	-- Reading the world -------------------------------------------------------

	t.test("pads are read from tagged models like the map's and the test ones", function()
		local folder = Fixture.build(ServerStorage, CFrame.new(0, 100, 0))
		local zones = WorldPads.zones(folder)
		table.sort(zones, function(a, b)
			return a.index < b.index
		end)
		folder:Destroy()
		expect.equal(#zones, 3)
		for index, pad in zones do
			expect.equal(pad.index, index)
			expect.equal(pad.size, Vector3.new(16, 10, 16))
		end
		-- The zone of the middle pad sits over its floor.
		expect.truthy(Pads.contains(zones[2].zone, zones[2].size, Vector3.new(0, 103, 0)))
		expect.falsy(Pads.contains(zones[2].zone, zones[2].size, Vector3.new(22, 103, 0)))
	end)
end
