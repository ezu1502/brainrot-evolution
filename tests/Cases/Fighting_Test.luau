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

	-- Always the largest horde, at the spawns in order.
	local LARGEST = {
		NextInteger = function(_self, _min, max)
			return max
		end,
	}

	local function setup()
		local env = {
			time = 100,
			position = { [PLAYER] = OUTSIDE, [OTHER] = OUTSIDE },
			players = { PLAYER, OTHER },
			data = Schema.default(1),
			auto = { [PLAYER] = "off", [OTHER] = "off" },
			sent = {},
		}
		Stats.setPower(env.data, N(100))
		env.feature = Fighting.new({
			net = {
				on = function(name, handler)
					env.handler = { name = name, run = handler }
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return env.data
				end,
			},
			rooms = function()
				return { [1] = ROOM }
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
			random = LARGEST :: any,
			autoMode = function(player)
				return env.auto[player]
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

	t.test("a strike too early does not happen and is not queued", function()
		local env = setup()
		enter(env, PLAYER)
		env.feature.strike(PLAYER, "light")
		run(env, 0.5)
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
		expect.equal(env.handler.name, "Strike")
		env.handler.run(PLAYER, "heavy")
		expectBig(lastHit(env).damage, N(320))
	end)

	-- Reading rooms from the world -------------------------------------------

	t.test("reads a tagged room: index, box and spawns in order", function()
		local folder = Instance.new("Folder")
		folder.Name = "WorldStagesTest"
		local model = Instance.new("Model")
		model:SetAttribute("StageIndex", 7)
		local anchors = Instance.new("Folder")
		anchors.Name = "Anchors"
		anchors.Parent = model
		local volume = Instance.new("Part")
		volume.Name = "RoomVolume"
		volume.Size = Vector3.new(72, 24, 72)
		volume.CFrame = CFrame.new(10, 12, 20)
		volume.Parent = anchors
		for number = 8, 1, -1 do
			local spawn = Instance.new("Part")
			spawn.Name = `EnemySpawn_{number}`
			spawn.Position = Vector3.new(number, 3, 0)
			spawn.Parent = anchors
		end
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
			for number, position in room.spawns do
				assert(position.X == number, "spawns out of order")
			end
			assert(#WorldStages.problems(8, folder) == 0, "unexpected problems")
			local problems = WorldStages.problems(9, folder)
			assert(#problems == 1 and string.find(problems[1], "8 enemy spawns"), "missing spawn problem")
		end)
		folder:Destroy()
		if not ok then
			error(problem)
		end
	end)
end
