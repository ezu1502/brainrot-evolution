-- Tests for the server's fighting (Server.features.Fighting) with a pretend
-- world, and for reading Stage rooms (Server.platform.WorldStages).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local CollectionService = game:GetService("CollectionService")
	local Fighting = require(server.features.Fighting)
	local WorldStages = require(server.platform.WorldStages)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Stages = require(shared.rules.Stages)
	local Stats = require(shared.rules.Stats)
	local EnemyBrain = require(server.features.EnemyBrain)
	local expect = t.expect

	local N = BigNum.fromNumber

	local function expectBig(actual, expected)
		if not actual or not BigNum.eq(actual, expected) then
			error(`expected {BigNum.serialize(expected)}, got {actual and BigNum.serialize(actual) or "nil"}`, 2)
		end
	end

	local PLAYER, OTHER = { Name = "Tester" }, { Name = "Other" }
	local CENTER = Vector3.new(0, 3, -208)
	local OUTSIDE = Vector3.new(0, 3, -100)

	-- Stage 1's room: spawns 1-4 within 10 studs of CENTER, 5-8 beyond.
	local ROOM = table.freeze({
		index = 1,
		volume = CFrame.new(0, 12, -208),
		size = Vector3.new(72, 24, 72),
		spawns = table.freeze({
			CENTER + Vector3.new(5, 0, 0),
			CENTER + Vector3.new(-5, 0, 0),
			CENTER + Vector3.new(0, 0, 8),
			CENTER + Vector3.new(0, 0, -10),
			CENTER + Vector3.new(20, 0, 0),
			CENTER + Vector3.new(-20, 0, 0),
			CENTER + Vector3.new(0, 0, 25),
			CENTER + Vector3.new(0, 0, -25),
		}),
		bossSpawn = nil,
	})

	-- Always the largest horde, at the spawns in order, all melee (0.99 is
	-- never under the shooter share) and attacking as late as allowed.
	local LARGEST = {
		NextInteger = function(_self, _min, max)
			return max
		end,
		NextNumber = function()
			return 0.99
		end,
	}

	-- Enemies that never move nor attack: for the strike tests.
	local function stillConfig()
		local config = table.clone(Balance.enemies) :: any
		config.firstAttack = { min = 1e6, max = 1e6 }
		config.melee = table.clone(config.melee)
		config.melee.speed = 1e-9
		config.shooter = table.clone(config.shooter)
		config.shooter.speed = 1e-9
		config.separation = 1e-9
		config.boss = table.clone(config.boss)
		config.boss.speed = 1e-9
		config.boss.volley = table.clone(config.boss.volley)
		config.boss.volley.every = 1e6
		return config
	end
	local STILL = EnemyBrain.new(stillConfig())

	local function setup(options)
		options = options or {}
		local env = {
			time = 100,
			position = { [PLAYER] = OUTSIDE, [OTHER] = OUTSIDE },
			players = { PLAYER, OTHER },
			data = Schema.default(1),
			auto = { [PLAYER] = "off", [OTHER] = "off" },
			owns = options.owns or {},
			held = {},
			respawned = {},
			sent = {},
			handlers = {},
		}
		Stats.setPower(env.data, N(100))
		env.feature = Fighting.new({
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
				update = function(_player, mutator)
					if env.notReady then
						return false
					end
					mutator(env.data)
					return true
				end,
			},
			rooms = function()
				return options.rooms or { [1] = ROOM }
			end,
			players = function()
				return env.players
			end,
			positionOf = function(player)
				return env.position[player]
			end,
			clock = function()
				return env.time
			end,
			random = (options.random or LARGEST) :: any,
			autoMode = function(player)
				return env.auto[player]
			end,
			entitlements = {
				has = function(_player, name)
					return env.owns[name] == true
				end,
			},
			useCredit = function(_player, key)
				env.credits = env.credits or {}
				local count = env.credits[key] or 0
				if count > 0 then
					env.credits[key] = count - 1
					return true
				end
				return false
			end,
			offerPurchase = function(_player, key)
				env.offers = env.offers or {}
				table.insert(env.offers, key)
			end,
			hold = function(player, held)
				env.held[player] = held
			end,
			respawn = function(player)
				env.respawned[player] = true
				env.position[player] = OUTSIDE
			end,
			toSpawn = function(player)
				env.sentToSpawn = (env.sentToSpawn or 0) + 1
				env.position[player] = OUTSIDE
			end,
			brain = options.brain or STILL,
			stages = options.stages,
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
		for _ = 1, math.round(seconds * 64) do
			env.time += 1 / 64
			env.heartbeat(1 / 64)
		end
	end

	local function enter(env, player)
		env.position[player] = CENTER
		env.feature.check()
	end

	local function sentOf(env, name, player)
		local list = {}
		for _, message in env.sent do
			if message.name == name and message.player == player then
				table.insert(list, message.payload)
			end
		end
		return list
	end

	local function lastHit(env)
		local hits = sentOf(env, "EnemiesHit", PLAYER)
		return hits[#hits]
	end

	t.test("entering a room spawns a private horde; leaving drops it", function()
		local env = setup()
		enter(env, PLAYER)
		expect.equal(env.feature.stageOf(PLAYER), 1)
		expect.equal(env.feature.stageOf(OTHER), nil)
		local states = sentOf(env, "StageState", PLAYER)
		expect.equal(#states, 1)
		expect.equal(states[1].stage, 1)
		expect.equal(#states[1].enemies, Balance.stages.enemies.max)
		for index, enemy in states[1].enemies do
			expect.equal(enemy.position, ROOM.spawns[index])
			expect.equal(enemy.kind, "melee")
			expectBig(enemy.health, Stages.default.enemyHealth(1))
			expectBig(enemy.maxHealth, Stages.default.enemyHealth(1))
		end
		expect.equal(#sentOf(env, "StageState", OTHER), 0)

		env.position[PLAYER] = OUTSIDE
		env.feature.check()
		states = sentOf(env, "StageState", PLAYER)
		expect.equal(#states, 2)
		expect.equal(states[2].stage, nil)
		expect.equal(#states[2].enemies, 0)
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
	end)

	t.test("nothing is sent while the player stays where they are", function()
		local env = setup()
		run(env, 1)
		expect.equal(#env.sent, 0)
		enter(env, PLAYER)
		run(env, 1)
		expect.equal(#sentOf(env, "StageState", PLAYER), 1)
	end)

	t.test("a light strike hits only the enemies in reach, for Power x1", function()
		local env = setup()
		enter(env, PLAYER)
		expect.truthy(env.feature.strike(PLAYER, "light"))
		local hit = lastHit(env)
		expect.equal(hit.kind, "light")
		expect.equal(hit.auto, false)
		expectBig(hit.damage, N(100))
		expect.equal(#hit.hits, 4) -- spawns 1 to 4
		for _, entry in hit.hits do
			expectBig(entry.health, N(400)) -- 500 - 100
		end
		local far = env.feature.enemiesOf(PLAYER)[hit.hits[4].id + 1]
		expect.truthy(far ~= nil)
		expectBig(far.health, N(500))
	end)

	t.test("a heavy strike deals 3.2x", function()
		local env = setup()
		enter(env, PLAYER)
		expect.truthy(env.feature.strike(PLAYER, "heavy"))
		expectBig(lastHit(env).damage, N(320))
		expectBig(lastHit(env).hits[1].health, N(180))
	end)

	t.test("an enemy at zero health is defeated and gone", function()
		local env = setup()
		Stats.setPower(env.data, N(250))
		enter(env, PLAYER)
		env.feature.strike(PLAYER, "light") -- 500 -> 250
		run(env, 0.7)
		env.feature.strike(PLAYER, "light") -- 250 -> 0
		local hit = lastHit(env)
		expect.truthy(BigNum.isZero(hit.hits[1].health))
		local left = 0
		for _ in env.feature.enemiesOf(PLAYER) do
			left += 1
		end
		expect.equal(left, 4)
	end)

	t.test("a strike in the void still happens and uses the cooldown", function()
		local env = setup()
		env.position[PLAYER] = CENTER + Vector3.new(30, 0, 30) -- inside, far from all
		env.feature.check()
		expect.truthy(env.feature.strike(PLAYER, "light"))
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), 0)
		expect.falsy(env.feature.strike(PLAYER, "light"))
	end)

	t.test("no strikes outside a Stage", function()
		local env = setup()
		expect.falsy(env.feature.strike(PLAYER, "light"))
		expect.falsy(env.feature.strike(PLAYER, "heavy"))
	end)

	t.test("strikes on the beat, arriving a little early or late, all count", function()
		local env = setup()
		enter(env, PLAYER)
		-- The client sends every 0.7 s; the network shifts each arrival by up
		-- to 0.08 s either way.
		local shifts = { 0, -0.05, 0.03, -0.08, 0.08, -0.08, 0.02, -0.06, 0.05, -0.07 }
		local accepted = 0
		for i, shift in shifts do
			env.time = 100 + (i - 1) * 0.7 + shift
			if env.feature.strike(PLAYER, "light") then
				accepted += 1
			end
		end
		expect.equal(accepted, #shifts)
	end)

	t.test("a strike too early does not happen and is not queued", function()
		local env = setup()
		enter(env, PLAYER)
		env.feature.strike(PLAYER, "light")
		run(env, 0.7 - Fighting.SLACK - 0.1)
		expect.falsy(env.feature.strike(PLAYER, "light"))
		run(env, 1)
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), 1) -- nothing came out later
	end)

	t.test("a little early (network jitter) counts, timed as if on time", function()
		local env = setup()
		enter(env, PLAYER)
		env.feature.strike(PLAYER, "light") -- at 100
		env.time = 100 + 0.7 - Fighting.SLACK / 2
		expect.truthy(env.feature.strike(PLAYER, "light"))
		-- Timed at the slack's edge: the next one cannot come sooner.
		env.time += 0.7 - Fighting.SLACK
		expect.falsy(env.feature.strike(PLAYER, "light"))
	end)

	t.test("a light and a heavy strike never land together", function()
		local env = setup()
		enter(env, PLAYER)
		expect.truthy(env.feature.strike(PLAYER, "light"))
		expect.falsy(env.feature.strike(PLAYER, "heavy"))
		env.time += Balance.combat.minGap
		expect.truthy(env.feature.strike(PLAYER, "heavy"))
	end)

	t.test("each player's horde is their own", function()
		local env = setup()
		enter(env, PLAYER)
		enter(env, OTHER)
		env.feature.strike(PLAYER, "light")
		for _, enemy in env.feature.enemiesOf(OTHER) do
			expectBig(enemy.health, N(500))
		end
		expect.equal(#sentOf(env, "EnemiesHit", OTHER), 0)
	end)

	t.test("the auto-clicker strikes light only with an enemy in reach", function()
		local env = setup()
		env.auto[PLAYER] = "free"
		enter(env, PLAYER)
		run(env, 0.1)
		local hits = sentOf(env, "EnemiesHit", PLAYER)
		expect.equal(#hits, 1)
		expect.equal(hits[1].kind, "light")
		expect.equal(hits[1].auto, true)
		-- At the light cooldown's pace.
		run(env, 0.55)
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), 1)
		run(env, 0.1)
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), 2)

		-- Out of reach: no strikes into the void.
		env.position[PLAYER] = CENTER + Vector3.new(30, 0, 30)
		local before = #sentOf(env, "EnemiesHit", PLAYER)
		run(env, 2)
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), before)
	end)

	t.test("with the auto-clicker off there are no automatic strikes", function()
		local env = setup()
		enter(env, PLAYER)
		run(env, 2)
		expect.equal(#sentOf(env, "EnemiesHit", PLAYER), 0)
	end)

	t.test("a player who leaves the game is forgotten", function()
		local env = setup()
		enter(env, PLAYER)
		env.left(PLAYER)
		expect.equal(env.feature.stageOf(PLAYER), nil)
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
	end)

	t.test("the Strike remote goes to the feature", function()
		local env = setup()
		enter(env, PLAYER)
		env.handlers.Strike(PLAYER, "heavy")
		expectBig(lastHit(env).damage, N(320))
	end)

	-- Enemies that fight back (step 3) -----------------------------------------

	-- Stage 1's room with a single spawn.
	local function soloRoom(offset)
		return {
			[1] = table.freeze({
				index = 1,
				volume = ROOM.volume,
				size = ROOM.size,
				spawns = { CENTER + offset },
				bossSpawn = nil,
			}),
		}
	end

	local function brainWith(change)
		local config = table.clone(Balance.enemies) :: any
		config.melee = table.clone(config.melee)
		config.shooter = table.clone(config.shooter)
		config.firstAttack = { min = 0, max = 0 }
		change(config)
		return EnemyBrain.new(config)
	end

	local ALL_SHOOTERS = {
		NextInteger = LARGEST.NextInteger,
		NextNumber = function()
			return 0
		end,
	}

	local function runUntil(env, name, seconds)
		for _ = 1, math.round(seconds * 64) do
			env.time += 1 / 64
			env.heartbeat(1 / 64)
			if #sentOf(env, name, PLAYER) > 0 then
				return true
			end
		end
		return false
	end

	t.test("entering fills the health: 0.7 x Power, at least 50", function()
		local env = setup()
		enter(env, PLAYER)
		local health, max = env.feature.healthOf(PLAYER)
		expectBig(max, N(70))
		expectBig(health, N(70))
		local states = sentOf(env, "HealthState", PLAYER)
		expect.equal(#states, 1)
		expect.equal(states[1].dead, false)
		expect.equal(env.feature.healthOf(OTHER), nil)
	end)

	t.test("melee enemies come close, wind up and hit", function()
		local env = setup({ brain = EnemyBrain.default })
		enter(env, PLAYER)
		run(env, 4)
		local windups = sentOf(env, "EnemyAction", PLAYER)
		expect.truthy(#windups > 0)
		expect.equal(windups[1].action, "windup")
		expect.equal(windups[1].duration, Balance.enemies.melee.windup)
		local hits = sentOf(env, "PlayerHit", PLAYER)
		expect.truthy(#hits > 0)
		expectBig(hits[1].damage, Stages.default.enemyDamage(1)) -- 7 in Stage 1
		local health = env.feature.healthOf(PLAYER)
		expect.truthy(BigNum.lt(health, N(70)))
		expect.truthy(#sentOf(env, "EnemiesMoved", PLAYER) > 0)
	end)

	t.test("stepping away during the wind-up dodges the hit", function()
		local brain = brainWith(function(c)
			c.melee.windup = 0.5
		end)
		local env = setup({ brain = brain, rooms = soloRoom(Vector3.new(4, 0, 0)) })
		enter(env, PLAYER)
		expect.truthy(runUntil(env, "EnemyAction", 1))
		env.position[PLAYER] = CENTER + Vector3.new(-25, 0, 0)
		run(env, 0.6)
		expect.equal(#sentOf(env, "PlayerHit", PLAYER), 0)
		-- Standing still, the next one lands.
		run(env, 6)
		expect.truthy(#sentOf(env, "PlayerHit", PLAYER) > 0)
	end)

	t.test("enemies never leave the room", function()
		local env = setup({ brain = EnemyBrain.default })
		enter(env, PLAYER)
		-- The player at the very edge: enemies stop at the wall margin.
		env.position[PLAYER] = CENTER + Vector3.new(35.5, 0, 0)
		run(env, 6)
		local limit = ROOM.volume.Position.X + ROOM.size.X / 2 - Balance.enemies.wallMargin
		for _, enemy in env.feature.enemiesOf(PLAYER) do
			expect.truthy(enemy.position.X <= limit + 1e-6)
		end
	end)

	t.test("a shot hits a player who stands still", function()
		local env = setup({ brain = EnemyBrain.default, random = ALL_SHOOTERS, rooms = soloRoom(Vector3.new(0, 0, 22)) })
		enter(env, PLAYER)
		expect.truthy(runUntil(env, "ProjectileFired", 3))
		local shot = sentOf(env, "ProjectileFired", PLAYER)[1]
		expect.truthy(math.abs(shot.velocity.Magnitude - Balance.enemies.shooter.projectileSpeed) < 1e-6)
		run(env, 1.2)
		local hits = sentOf(env, "PlayerHit", PLAYER)
		expect.equal(#hits, 1)
		expect.equal(hits[1].projectile, shot.id)
	end)

	t.test("a shot can be dodged by moving aside", function()
		local env = setup({ brain = EnemyBrain.default, random = ALL_SHOOTERS, rooms = soloRoom(Vector3.new(0, 0, 22)) })
		enter(env, PLAYER)
		expect.truthy(runUntil(env, "ProjectileFired", 3))
		env.position[PLAYER] = CENTER + Vector3.new(8, 0, 0)
		run(env, 1.2)
		expect.equal(#sentOf(env, "PlayerHit", PLAYER), 0)
	end)

	t.test("health recovers 15%/s, from 1.5 s after the last strike", function()
		local brain = brainWith(function(c)
			c.melee.windup = 0.05
			c.melee.cooldown = 1e6 -- one hit only
		end)
		local env = setup({ brain = brain, rooms = soloRoom(Vector3.new(3, 0, 0)) })
		enter(env, PLAYER)
		-- A strike first: no recovery for 1.5 s, while the enemy hits once.
		expect.truthy(env.feature.strike(PLAYER, "light"))
		run(env, 0.3)
		expectBig(env.feature.healthOf(PLAYER), N(63)) -- 70 - 7
		run(env, 1.1)
		expectBig(env.feature.healthOf(PLAYER), N(63))
		run(env, 0.6) -- 0.5 s past the delay: + 70 x 15% x 0.5
		local health = BigNum.toNumber((env.feature.healthOf(PLAYER)))
		expect.truthy(health > 63 + 4 and health < 63 + 7)
		run(env, 3)
		expectBig(env.feature.healthOf(PLAYER), N(70))
	end)

	local function deadlyEnv(owns)
		local brain = brainWith(function(c)
			c.melee.windup = 0.05
			c.melee.cooldown = 0.5
			c.melee.damageFactor = 100
		end)
		local env = setup({ brain = brain, rooms = soloRoom(Vector3.new(3, 0, 0)), owns = owns })
		enter(env, PLAYER)
		run(env, 0.3)
		return env
	end

	t.test("at zero health the player dies, is held and cannot strike", function()
		local env = deadlyEnv()
		expect.truthy(env.feature.isDead(PLAYER))
		expect.equal(env.held[PLAYER], true)
		local states = sentOf(env, "HealthState", PLAYER)
		expect.equal(states[#states].dead, true)
		expect.truthy(BigNum.isZero(states[#states].health))
		expect.falsy(env.feature.strike(PLAYER, "light"))
		-- While dead nothing happens: no more hits, no room changes.
		local hits = #sentOf(env, "PlayerHit", PLAYER)
		env.position[PLAYER] = OUTSIDE
		run(env, 2)
		expect.equal(#sentOf(env, "PlayerHit", PLAYER), hits)
		expect.equal(env.feature.stageOf(PLAYER), 1)
	end)

	t.test("paid choices need the entitlement", function()
		local env = deadlyEnv({})
		expect.falsy(env.feature.choose(PLAYER, "revive"))
		expect.falsy(env.feature.choose(PLAYER, "clear"))
		expect.truthy(env.feature.isDead(PLAYER))
		expect.falsy(env.feature.choose(PLAYER, "fly"))
	end)

	t.test("a paid choice takes a purchase credit, or asks the client to buy (Phase 9)", function()
		local env = deadlyEnv({})
		expect.falsy(env.feature.choose(PLAYER, "revive"))
		expect.equal(env.offers[1], "revive")
		expect.falsy(env.feature.choose(PLAYER, "clear"))
		expect.equal(env.offers[2], "clearStage")
		env.credits = { revive = 1 }
		expect.truthy(env.feature.choose(PLAYER, "revive"))
		expect.equal(env.credits.revive, 0)
		expect.falsy(env.feature.isDead(PLAYER))
	end)

	t.test("revive: full health on the spot, the horde waits a moment", function()
		local env = deadlyEnv({ revive = true })
		expect.truthy(env.feature.choose(PLAYER, "revive"))
		expect.falsy(env.feature.isDead(PLAYER))
		expect.equal(env.held[PLAYER], false)
		expectBig(env.feature.healthOf(PLAYER), N(70))
		local hits = #sentOf(env, "PlayerHit", PLAYER)
		run(env, Fighting.REVIVE_GRACE - 0.2)
		expect.equal(#sentOf(env, "PlayerHit", PLAYER), hits)
		expect.equal(env.feature.stageOf(PLAYER), 1)
		expect.truthy(next(env.feature.enemiesOf(PLAYER)) ~= nil)
	end)

	t.test("clear this Stage: the rest of the horde is gone, then revive", function()
		local env = deadlyEnv({ clearStage = true })
		expect.truthy(env.feature.choose(PLAYER, "clear"))
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
		local states = sentOf(env, "StageState", PLAYER)
		expect.equal(states[#states].stage, 1)
		expect.equal(#states[#states].enemies, 0)
		expect.falsy(env.feature.isDead(PLAYER))
		expectBig(env.feature.healthOf(PLAYER), N(70))
	end)

	t.test("return: back to the spawn, the horde dropped", function()
		local env = deadlyEnv({})
		expect.truthy(env.feature.choose(PLAYER, "return"))
		expect.equal(env.respawned[PLAYER], true)
		expect.equal(env.held[PLAYER], false)
		expect.equal(env.feature.stageOf(PLAYER), nil)
		expect.falsy(env.feature.isDead(PLAYER))
		local states = sentOf(env, "StageState", PLAYER)
		expect.equal(states[#states].stage, nil)
		-- A choice when alive does nothing.
		expect.falsy(env.feature.choose(PLAYER, "return"))
	end)

	t.test("the DeathChoice remote goes to the feature", function()
		local env = deadlyEnv({ revive = true })
		env.handlers.DeathChoice(PLAYER, "revive")
		expect.falsy(env.feature.isDead(PLAYER))
	end)

	-- The run (step 4) -----------------------------------------------------------

	-- Two rooms in a row, a corridor between them, and Stage 1's pads.
	local CORRIDOR = Vector3.new(0, 3, -254)
	local STAGE_2 = Vector3.new(0, 3, -300)
	local FREE_PAD = CENTER + Vector3.new(21, 0, -30)
	local PAID_PAD = CENTER + Vector3.new(-21, 0, -30)
	local function routeRooms(spawnOffset)
		local function pad(at, multiplier, paid)
			return { multiplier = multiplier, paid = paid, zone = CFrame.new(at + Vector3.new(0, 1, 0)), size = Vector3.new(8, 8, 8) }
		end
		return {
			[1] = table.freeze({
				index = 1,
				volume = ROOM.volume,
				size = ROOM.size,
				spawns = { CENTER + spawnOffset },
				bossSpawn = nil,
				corridors = {},
				returnPads = { pad(FREE_PAD, 1, false), pad(PAID_PAD, 2, true) },
			}),
			[2] = table.freeze({
				index = 2,
				volume = CFrame.new(0, 12, -300),
				size = ROOM.size,
				spawns = { STAGE_2 + spawnOffset },
				bossSpawn = nil,
				corridors = { { cframe = CFrame.new(0, 12, -254), size = Vector3.new(28, 24, 16) } },
				returnPads = {},
			}),
		}
	end

	-- A run in Stage 1 with a single enemy that one strike defeats.
	local function runEnv(options)
		options = options or {}
		options.rooms = routeRooms(Vector3.new(3, 0, 0))
		local env = setup(options)
		Stats.setPower(env.data, N(1000)) -- one light strike: 1000 >= 500
		enter(env, PLAYER)
		return env
	end

	local function move(env, position)
		env.position[PLAYER] = position
		env.feature.check()
	end

	t.test("entering Stage 1 starts a run", function()
		local env = runEnv()
		expect.truthy(env.feature.inJourney(PLAYER))
		local runs = sentOf(env, "JourneyState", PLAYER)
		expect.equal(#runs, 1)
		expect.equal(runs[1].active, true)
		expect.equal(#runs[1].cleared, 0)
	end)

	t.test("defeating the whole horde clears the Stage and saves the record", function()
		local env = runEnv()
		expect.truthy(env.feature.strike(PLAYER, "light"))
		local cleared = sentOf(env, "StageCleared", PLAYER)
		expect.equal(#cleared, 1)
		expect.equal(cleared[1].stage, 1)
		expectBig(cleared[1].trophies, N(10))
		expect.equal(cleared[1].nextStage, 2)
		local runs = sentOf(env, "JourneyState", PLAYER)
		expect.equal(table.concat(runs[#runs].cleared, ","), "1")
		expect.equal(Stats.highestStageClearedOf(env.data), 1)
		-- No Trophies yet: only a Return Pad pays.
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
	end)

	t.test("the record never goes down", function()
		local env = runEnv()
		Stats.setHighestStageCleared(env.data, 7)
		env.feature.strike(PLAYER, "light")
		expect.equal(Stats.highestStageClearedOf(env.data), 7)
	end)

	t.test("Stage 2 opens only after Stage 1 is cleared in the run", function()
		local env = runEnv()
		move(env, CORRIDOR)
		move(env, STAGE_2)
		expect.equal(env.feature.stageOf(PLAYER), nil) -- not opened: nothing there
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
		move(env, CENTER)
		env.feature.strike(PLAYER, "light")
		move(env, CORRIDOR)
		move(env, STAGE_2)
		expect.equal(env.feature.stageOf(PLAYER), 2)
		expect.truthy(next(env.feature.enemiesOf(PLAYER)) ~= nil)
	end)

	t.test("a Stage reached without the run (a teleport) gives nothing", function()
		local env = setup({ rooms = routeRooms(Vector3.new(3, 0, 0)) })
		move(env, STAGE_2)
		expect.equal(env.feature.stageOf(PLAYER), nil)
		expect.falsy(env.feature.inJourney(PLAYER))
		expect.falsy(env.feature.strike(PLAYER, "light"))
	end)

	t.test("a cleared Stage stays empty for the rest of the run", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light")
		move(env, CORRIDOR)
		move(env, CENTER)
		expect.equal(env.feature.stageOf(PLAYER), 1)
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
		local states = sentOf(env, "StageState", PLAYER)
		expect.equal(states[#states].cleared, true)
	end)

	t.test("fleeing an unfinished Stage starts its horde over", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light") -- Stage 1 cleared
		move(env, CORRIDOR)
		move(env, STAGE_2)
		local first = next(env.feature.enemiesOf(PLAYER))
		move(env, CORRIDOR) -- fled
		expect.equal(next(env.feature.enemiesOf(PLAYER)), nil)
		move(env, STAGE_2)
		local again = next(env.feature.enemiesOf(PLAYER))
		expect.truthy(again ~= nil and again ~= first) -- a new horde
		expect.truthy(env.feature.inJourney(PLAYER)) -- the run goes on
	end)

	t.test("a Return Pad does nothing before its Stage is cleared", function()
		local env = runEnv()
		move(env, FREE_PAD)
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 0)
		expect.equal(env.sentToSpawn, nil)
	end)

	t.test("a Return Pad pays its Stage's Trophies, ends the run and sends to the spawn", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light")
		move(env, FREE_PAD)
		local paid = sentOf(env, "TrophiesCollected", PLAYER)
		expect.equal(#paid, 1)
		expect.equal(paid[1].stage, 1)
		expect.equal(paid[1].multiplier, 1)
		expectBig(paid[1].amount, N(10))
		expectBig(Stats.trophiesOf(env.data), N(10))
		expect.equal(env.sentToSpawn, 1)
		expect.falsy(env.feature.inJourney(PLAYER))
		expect.equal(env.feature.stageOf(PLAYER), nil)
		-- Paid once: back on the pad later there is no run to pay.
		move(env, OUTSIDE)
		move(env, FREE_PAD)
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 1)
	end)

	t.test("a paid pad needs the entitlement, and pays its multiplier", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light")
		move(env, PAID_PAD)
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 0)
		-- Phase 9: its pass is offered, once every OFFER_EVERY seconds.
		expect.equal(env.offers[1], "returnPad2x")
		env.feature.check()
		expect.equal(#env.offers, 1)

		local owner = runEnv({ owns = { returnPad2x = true } })
		owner.feature.strike(PLAYER, "light")
		owner.position[PLAYER] = PAID_PAD
		owner.feature.check()
		expectBig(Stats.trophiesOf(owner.data), N(20))
	end)

	t.test("while the data cannot change, the pad waits and pays later", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light")
		env.notReady = true
		move(env, FREE_PAD)
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 0)
		expect.truthy(env.feature.inJourney(PLAYER))
		env.notReady = false
		env.feature.check()
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 1)
	end)

	t.test("walking back to the plaza ends the run; the next one starts over", function()
		local env = runEnv()
		env.feature.strike(PLAYER, "light")
		move(env, OUTSIDE)
		expect.falsy(env.feature.inJourney(PLAYER))
		local runs = sentOf(env, "JourneyState", PLAYER)
		expect.equal(runs[#runs].active, false)
		move(env, CENTER)
		expect.truthy(next(env.feature.enemiesOf(PLAYER)) ~= nil) -- a new horde
		expect.equal(#sentOf(env, "TrophiesCollected", PLAYER), 0)
	end)

	t.test("a corridor between rooms is not the plaza", function()
		local env = runEnv()
		move(env, CORRIDOR)
		expect.truthy(env.feature.inJourney(PLAYER))
	end)

	t.test("dying and choosing Return ends the run", function()
		local env = deadlyEnv({})
		expect.truthy(env.feature.inJourney(PLAYER))
		env.feature.choose(PLAYER, "return")
		expect.falsy(env.feature.inJourney(PLAYER))
	end)

	t.test("Clear this Stage counts as clearing it", function()
		local env = deadlyEnv({ clearStage = true })
		env.feature.choose(PLAYER, "clear")
		local cleared = sentOf(env, "StageCleared", PLAYER)
		expect.equal(#cleared, 1)
		expect.equal(cleared[1].stage, 1)
		expect.equal(Stats.highestStageClearedOf(env.data), 1)
	end)

	t.test("a teleport starts a run at its Stage, with full health", function()
		local env = setup({ rooms = routeRooms(Vector3.new(3, 0, 0)) })
		expect.truthy(env.feature.beginAt(PLAYER, 2))
		expect.truthy(env.feature.inJourney(PLAYER))
		local runs = sentOf(env, "JourneyState", PLAYER)
		expect.equal(runs[#runs].active, true)
		move(env, STAGE_2)
		expect.equal(env.feature.stageOf(PLAYER), 2)
		expect.truthy(next(env.feature.enemiesOf(PLAYER)) ~= nil)
		expectBig((env.feature.healthOf(PLAYER)), N(70))
		-- Not again while the run goes on.
		expect.falsy(env.feature.beginAt(PLAYER, 1))
	end)

	t.test("no Rebirth during a run", function()
		local Rebirth = require(server.features.Rebirth)
		local Progression = require(shared.rules.Progression)
		local data = Schema.default(1)
		Stats.setPower(data, Progression.default.requiredFor(5))
		local inRun = true
		local feature = Rebirth.new({
			net = { on = function() end },
			playerData = {
				get = function()
					return data
				end,
				update = function(_player, mutator)
					mutator(data)
					return true
				end,
			},
			blocked = function()
				return inRun
			end,
		})
		expect.falsy(feature.rebirth(PLAYER))
		expect.equal(Stats.rebirthsOf(data), 0)
		inRun = false
		expect.truthy(feature.rebirth(PLAYER))
		expect.equal(Stats.rebirthsOf(data), 1)
	end)

	-- Bosses (step 5) -------------------------------------------------------------

	local Health = require(shared.rules.Health)
	local BOSS_AT = CENTER + Vector3.new(0, 0, -8)

	-- Stage rules with a boss in Stage 1, with a horde or alone.
	local function bossStages(horde)
		local config = table.clone(Balance.stages) :: any
		config.bosses = { { stage = 1, horde = horde } }
		return Stages.new(config, Health.default)
	end

	local function bossRoom()
		return {
			[1] = table.freeze({
				index = 1,
				volume = ROOM.volume,
				size = ROOM.size,
				spawns = { CENTER + Vector3.new(3, 0, 0) },
				bossSpawn = BOSS_AT,
				corridors = {},
				returnPads = {},
			}),
		}
	end

	local function bossEnv(options)
		options = options or {}
		options.rooms = bossRoom()
		options.stages = options.stages or bossStages(true)
		local env = setup(options)
		Stats.setPower(env.data, N(1000))
		enter(env, PLAYER)
		return env
	end

	t.test("the boss appears only once the horde is down", function()
		local env = bossEnv()
		expect.equal(#sentOf(env, "BossSpawned", PLAYER), 0)
		env.feature.strike(PLAYER, "light") -- the horde's only enemy
		local spawned = sentOf(env, "BossSpawned", PLAYER)
		expect.equal(#spawned, 1)
		local boss = spawned[1].enemy
		expect.equal(boss.kind, "boss")
		expectBig(boss.maxHealth, BigNum.mul(Stages.default.enemyHealth(1), N(Balance.enemies.boss.healthFactor)))
		expect.equal(boss.position.X, BOSS_AT.X)
		expect.equal(boss.position.Z, BOSS_AT.Z)
		-- Not cleared yet: the boss is still up.
		expect.equal(#sentOf(env, "StageCleared", PLAYER), 0)
		expect.truthy(next(env.feature.enemiesOf(PLAYER)) ~= nil)
	end)

	t.test("defeating the boss pays half the pad reward at once, then clears the Stage", function()
		local env = bossEnv()
		env.feature.strike(PLAYER, "light") -- horde down: 2000 health boss
		run(env, 0.75)
		env.feature.strike(PLAYER, "light")
		expect.equal(#sentOf(env, "BossDefeated", PLAYER), 0)
		run(env, 0.75)
		env.feature.strike(PLAYER, "light")
		local defeated = sentOf(env, "BossDefeated", PLAYER)
		expect.equal(#defeated, 1)
		expect.equal(defeated[1].stage, 1)
		expectBig(defeated[1].amount, N(5)) -- half of 10, no trip back
		expectBig(Stats.trophiesOf(env.data), N(5))
		expect.equal(#sentOf(env, "StageCleared", PLAYER), 1)
		expect.truthy(env.feature.inJourney(PLAYER))
	end)

	t.test("a boss that comes alone is there from the start", function()
		local env = bossEnv({ stages = bossStages(false) })
		local states = sentOf(env, "StageState", PLAYER)
		local enemies = states[#states].enemies
		expect.equal(#enemies, 1)
		expect.equal(enemies[1].kind, "boss")
	end)

	local function slamBrain(change)
		return brainWith(function(c)
			c.boss = table.clone(c.boss)
			c.boss.slam = table.clone(c.boss.slam)
			c.boss.volley = table.clone(c.boss.volley)
			c.boss.slam.windup = 0.3
			c.boss.volley.every = 1e6
			if change then
				change(c)
			end
		end)
	end

	t.test("the slam hits inside its circle", function()
		local env = bossEnv({ stages = bossStages(false), brain = slamBrain() })
		expect.truthy(runUntil(env, "EnemyAction", 1))
		local slam = sentOf(env, "EnemyAction", PLAYER)[1]
		expect.equal(slam.action, "slam")
		expect.equal(slam.radius, Balance.enemies.boss.slam.radius)
		run(env, 0.4)
		local hits = sentOf(env, "PlayerHit", PLAYER)
		expect.equal(#hits, 1)
		-- 7 in Stage 1, x2 for a boss.
		expectBig(hits[1].damage, N(7 * Balance.enemies.boss.damageFactor * Balance.enemies.boss.slam.damageFactor))
	end)

	t.test("leaving the circle in time dodges the slam", function()
		local env = bossEnv({ stages = bossStages(false), brain = slamBrain() })
		expect.truthy(runUntil(env, "EnemyAction", 1))
		env.position[PLAYER] = CENTER + Vector3.new(0, 0, 10) -- 18 from the slam
		run(env, 0.4)
		expect.equal(#sentOf(env, "PlayerHit", PLAYER), 0)
	end)

	t.test("the boss fires fans of shots", function()
		local brain = slamBrain(function(c)
			c.boss.slam.cooldown = 1e6
			c.boss.volley.every = 0.4
		end)
		local env = bossEnv({ stages = bossStages(false), brain = brain })
		expect.truthy(runUntil(env, "ProjectileFired", 1))
		expect.equal(#sentOf(env, "ProjectileFired", PLAYER), Balance.enemies.boss.volley.shots)
	end)

	t.test("Clear this Stage on a boss Stage clears it but pays no boss reward", function()
		local brain = slamBrain(function(c)
			c.boss.slam.windup = 0.05
			c.boss.slam.damageFactor = 1000
		end)
		local env = bossEnv({ stages = bossStages(false), brain = brain, owns = { clearStage = true } })
		run(env, 0.5)
		expect.truthy(env.feature.isDead(PLAYER))
		expect.truthy(env.feature.choose(PLAYER, "clear"))
		expect.equal(#sentOf(env, "StageCleared", PLAYER), 1)
		expect.equal(#sentOf(env, "BossDefeated", PLAYER), 0)
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
	end)

	-- Reading rooms from the world -------------------------------------------

	t.test("reads a tagged room: index, box and spawns in order", function()
		local folder = Instance.new("Folder")
		folder.Name = "WorldStagesTest"
		local model = Instance.new("Model")
		model:SetAttribute("StageIndex", 7)
		model:SetAttribute("WorldId", "World2")
		local anchors = Instance.new("Folder")
		anchors.Name = "Anchors"
		anchors.Parent = model
		local volume = Instance.new("Part")
		volume.Name = "RoomVolume"
		volume.Size = Vector3.new(72, 24, 72)
		volume.CFrame = CFrame.new(10, 12, 20)
		volume.Parent = anchors
		local arrival = Instance.new("Part")
		arrival.Name = "Arrival"
		arrival.Position = Vector3.new(10, 3, 50)
		arrival.Parent = anchors
		for number = 8, 1, -1 do
			local spawn = Instance.new("Part")
			spawn.Name = `EnemySpawn_{number}`
			spawn.Position = Vector3.new(number, 3, 0)
			spawn.Parent = anchors
		end
		-- The corridor into the room, and a Return Pad that pays 2x.
		local collision = Instance.new("Folder")
		collision.Name = "Collision"
		collision.Parent = model
		local floor = Instance.new("Part")
		floor.Name = "EntryFloor"
		floor.Size = Vector3.new(28, 2, 16)
		floor.CFrame = CFrame.new(10, -1, 64)
		floor.Parent = collision
		local pad = Instance.new("Model")
		pad.Name = "ReturnPad_2x"
		pad:SetAttribute("Multiplier", 2)
		pad:SetAttribute("Paid", true)
		local zone = Instance.new("Part")
		zone.Name = "PadZone"
		zone.Size = Vector3.new(8, 8, 8)
		zone.CFrame = CFrame.new(20, 4, 40)
		zone.Parent = pad
		pad.Parent = model
		CollectionService:AddTag(pad, "ReturnPad")
		local spawnPoint = Instance.new("Part")
		spawnPoint.Name = "SpawnPoint_1"
		spawnPoint.Position = Vector3.new(0, 0.5, 300)
		spawnPoint.Parent = folder
		model.Parent = folder
		CollectionService:AddTag(model, "StageRoom")
		folder.Parent = game:GetService("ServerStorage")

		local ok, problem = pcall(function()
			local rooms = WorldStages.read(folder)
			local room = rooms[7]
			assert(room, "room 7 not read")
			assert(room.size == Vector3.new(72, 24, 72), "wrong size")
			assert(room.volume.Position == Vector3.new(10, 12, 20), "wrong box")
			assert(#room.spawns == 8, "wrong spawn count")
			assert(room.world == "World2", "world not read")
			assert(room.arrival == Vector3.new(10, 3, 50), "arrival not read")
			for number, position in room.spawns do
				assert(position.X == number, "spawns out of order")
			end
			local corridors = room.corridors or {}
			assert(#corridors == 1, "corridor not read")
			assert(corridors[1].size == Vector3.new(28, 24, 16), "wrong corridor size")
			assert(corridors[1].cframe.Position == Vector3.new(10, 12, 64), "corridor not on its floor")
			local pads = room.returnPads or {}
			assert(#pads == 1 and pads[1].multiplier == 2 and pads[1].paid == true, "pad not read")
			assert(pads[1].zone.Position == Vector3.new(20, 4, 40), "wrong pad zone")
			-- On the route: in the room, in the corridor, or just past a wall.
			assert(WorldStages.inRoute(rooms, Vector3.new(10, 3, 20)), "room is not on the route")
			assert(WorldStages.inRoute(rooms, Vector3.new(10, 3, 64)), "corridor is not on the route")
			assert(WorldStages.inRoute(rooms, Vector3.new(10, 3, 58)), "the gap between them is not on the route")
			assert(not WorldStages.inRoute(rooms, Vector3.new(10, 3, 120)), "the plaza is on the route")
			local points = WorldStages.spawnPoints(folder)
			assert(#points == 1 and points[1] == Vector3.new(0, 0.5, 300), "spawn point not read")
			assert(#WorldStages.problems(8, folder) == 0, "unexpected problems")
			local problems = WorldStages.problems(9, folder)
			assert(#problems == 1 and string.find(problems[1], "8 enemy spawns"), "missing spawn problem")
			-- Room 7 is not a boss room in the map: Balance saying so is reported.
			assert(#WorldStages.problems(8, folder, { [3] = true }) == 0, "a boss elsewhere is not a problem")
			local bossProblems = WorldStages.problems(8, folder, { [7] = true })
			assert(#bossProblems == 2, "a boss mismatch must report the flag and the missing BossSpawn")
		end)
		folder:Destroy()
		if not ok then
			error(problem)
		end
	end)
	-- Upgrades (Phase 5): values come from Balance, so they may change freely.
	local upgradeRules = require(game:GetService("ReplicatedStorage").Shared.rules.Upgrades).default

	t.test("the Damage Upgrade multiplies strike damage", function()
		local env = setup()
		Stats.setUpgradeLevel(env.data, "damage", 3)
		enter(env, PLAYER)
		env.feature.strike(PLAYER, "light")
		expectBig(lastHit(env).damage, BigNum.mul(N(100), N(upgradeRules.valueAt("damage", 3))))
	end)

	t.test("the Max Health Upgrade multiplies max health", function()
		local plain = setup()
		enter(plain, PLAYER)
		local _, baseMax = plain.feature.healthOf(PLAYER)
		local env = setup()
		Stats.setUpgradeLevel(env.data, "maxHealth", 2)
		enter(env, PLAYER)
		local health, max = env.feature.healthOf(PLAYER)
		expectBig(max, BigNum.mul(baseMax :: any, N(upgradeRules.valueAt("maxHealth", 2))))
		expectBig(health, max :: any)
	end)

	t.test("the Attack Speed Upgrade shortens the wait, by hand and automatic", function()
		local top = upgradeRules.maxLevel("attackSpeed")
		local wait = upgradeRules.valueAt("attackSpeed", top)
		local base = upgradeRules.valueAt("attackSpeed", 0)
		local env = setup()
		Stats.setUpgradeLevel(env.data, "attackSpeed", top)
		enter(env, PLAYER)
		expect.truthy(env.feature.strike(PLAYER, "light"))
		run(env, wait + 0.02)
		expect.truthy(env.feature.strike(PLAYER, "light"))
		if wait + 0.02 < base - Fighting.SLACK then
			local plain = setup()
			enter(plain, PLAYER)
			plain.feature.strike(PLAYER, "light")
			run(plain, wait + 0.02)
			expect.falsy(plain.feature.strike(PLAYER, "light"))
		end
		-- The auto-clicker follows the same wait.
		local auto = setup()
		Stats.setUpgradeLevel(auto.data, "attackSpeed", top)
		auto.auto[PLAYER] = "free"
		Stats.setPower(auto.data, N(1)) -- nobody falls, so every strike has a target
		enter(auto, PLAYER)
		run(auto, 1)
		local strikes = #sentOf(auto, "EnemiesHit", PLAYER)
		expect.truthy(strikes >= math.floor(1 / wait))
	end)

	t.test("the Trophy Bonus Upgrade raises Return Pad pay", function()
		local env = runEnv()
		Stats.setUpgradeLevel(env.data, "trophyBonus", 3)
		env.feature.strike(PLAYER, "light")
		move(env, FREE_PAD)
		local expected = Stats.withTrophyBonus(N(10), upgradeRules.valueAt("trophyBonus", 3))
		expectBig(sentOf(env, "TrophiesCollected", PLAYER)[1].amount, expected)
		expectBig(Stats.trophiesOf(env.data), expected)
	end)

	t.test("the Trophy Bonus Upgrade raises the boss reward too", function()
		local env = bossEnv()
		Stats.setUpgradeLevel(env.data, "trophyBonus", 5)
		for _ = 1, 3 do
			env.feature.strike(PLAYER, "light")
			run(env, 0.75)
		end
		local expected = Stats.withTrophyBonus(N(5), upgradeRules.valueAt("trophyBonus", 5))
		expectBig(sentOf(env, "BossDefeated", PLAYER)[1].amount, expected)
	end)
end
