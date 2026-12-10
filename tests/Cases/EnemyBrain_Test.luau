-- Tests for what an enemy does in one tick (Server.features.EnemyBrain).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local EnemyBrain = require(server.features.EnemyBrain)
	local Balance = require(shared.config.Balance)
	local expect = t.expect

	local brain = EnemyBrain.default
	local BOUNDS = { min = Vector3.new(-36, 0, -36), max = Vector3.new(36, 24, 36) }
	local ZERO_RANDOM = {
		NextNumber = function()
			return 0
		end,
	}

	local function context(now, target, others)
		return { now = now, dt = 0.05, target = target, others = others or {}, bounds = BOUNDS }
	end

	t.test("the approved numbers are valid", function()
		expect.equal(EnemyBrain.validate(Balance.enemies), nil)
		expect.equal(Balance.enemies.melee.windup, 0.6)
		expect.equal(Balance.enemies.shooter.range, 22)
	end)

	t.test("the first attack waits a little, at random within the range", function()
		local body = brain.newEnemy("melee", Vector3.new(0, 3, 0), 10, ZERO_RANDOM :: any)
		expect.equal(body.readyAt, 10 + Balance.enemies.firstAttack.min)
	end)

	t.test("a melee enemy walks to the player, keeps its height", function()
		local body = brain.newEnemy("melee", Vector3.new(0, 3, 20), 0, ZERO_RANDOM :: any)
		local action = brain.step(body, context(0, Vector3.new(0, 5, 0)))
		expect.equal(action, nil)
		expect.near(body.position.Z, 20 - Balance.enemies.melee.speed * 0.05, 1e-4) -- Vector3 is single precision
		expect.equal(body.position.Y, 3)
	end)

	t.test("close enough and ready: winds up, stands still, then strikes", function()
		local body = brain.newEnemy("melee", Vector3.new(0, 3, 4), 0, ZERO_RANDOM :: any)
		local target = Vector3.new(0, 3, 0)
		local action = brain.step(body, context(1, target))
		expect.equal(action and action.kind, "windup")
		expect.equal(action and action.duration, Balance.enemies.melee.windup)
		local before = body.position
		expect.equal(brain.step(body, context(1.3, Vector3.new(0, 3, 10))), nil)
		expect.equal(body.position, before) -- no moving while winding up
		local strike = brain.step(body, context(1 + Balance.enemies.melee.windup, target))
		expect.equal(strike and strike.kind, "strike")
		-- Then it waits the cooldown.
		expect.equal(brain.step(body, context(2, target)), nil)
		local again = brain.step(body, context(1 + Balance.enemies.melee.windup + Balance.enemies.melee.cooldown, target))
		expect.equal(again and again.kind, "windup")
	end)

	t.test("a shooter keeps its distance and fires at the player", function()
		local far = brain.newEnemy("shooter", Vector3.new(0, 3, 30), 0, ZERO_RANDOM :: any)
		brain.step(far, context(0, Vector3.new(0, 3, 0)))
		expect.truthy(far.position.Z < 30) -- closer
		local near = brain.newEnemy("shooter", Vector3.new(0, 3, 5), 0, ZERO_RANDOM :: any)
		brain.step(near, context(0, Vector3.new(0, 3, 0)))
		expect.truthy(near.position.Z > 5) -- backs away
		local ready = brain.newEnemy("shooter", Vector3.new(0, 3, 22), 0, ZERO_RANDOM :: any)
		local action = brain.step(ready, context(5, Vector3.new(0, 3, 0)))
		expect.equal(action and action.kind, "fire")
		local direction = action and action.direction
		expect.truthy(direction and (direction - Vector3.new(0, 0, -1)).Magnitude < 1e-4)
		expect.equal(brain.step(ready, context(5.1, Vector3.new(0, 3, 0))), nil)
	end)

	t.test("enemies push apart and stay inside the room", function()
		local body = brain.newEnemy("melee", Vector3.new(0, 3, 0), 0, ZERO_RANDOM :: any)
		body.readyAt = math.huge
		brain.step(body, context(0, Vector3.new(0, 3, 2), { Vector3.new(1, 3, 0) }))
		expect.truthy(body.position.X < 0) -- pushed away from the other
		local edge = brain.newEnemy("melee", Vector3.new(34, 3, 0), 0, ZERO_RANDOM :: any)
		for step = 1, 100 do
			brain.step(edge, context(step * 0.05, Vector3.new(60, 3, 0)))
		end
		expect.truthy(edge.position.X <= 36 - Balance.enemies.wallMargin + 1e-4)
	end)

	local boss = Balance.enemies.boss

	t.test("the boss slams when close: shows the circle, stands still, then hits", function()
		local body = brain.newEnemy("boss", Vector3.new(0, 3, 6), 0, ZERO_RANDOM :: any)
		body.volleyAt = math.huge
		local target = Vector3.new(0, 3, 0)
		local now = body.readyAt
		local windup = brain.step(body, context(now, target))
		expect.equal(windup and windup.kind, "slamWindup")
		expect.equal(windup and windup.radius, boss.slam.radius)
		expect.equal(windup and windup.duration, boss.slam.windup)
		local before = body.position
		expect.equal(brain.step(body, context(now + 0.5, Vector3.new(0, 3, 40))), nil)
		expect.equal(body.position, before)
		local slam = brain.step(body, context(now + boss.slam.windup, target))
		expect.equal(slam and slam.kind, "slam")
		expect.equal(slam and slam.center, before)
	end)

	t.test("the boss fires a fan of shots at the player", function()
		local body = brain.newEnemy("boss", Vector3.new(0, 3, 30), 0, ZERO_RANDOM :: any)
		body.readyAt = math.huge
		local action = brain.step(body, context(body.volleyAt :: number, Vector3.new(0, 3, 0)))
		expect.equal(action and action.kind, "volley")
		local directions = (action and action.directions) or {}
		expect.equal(#directions, boss.volley.shots)
		-- The middle one points at the player; the outer ones spread apart.
		expect.truthy((directions[2] - Vector3.new(0, 0, -1)).Magnitude < 1e-4)
		local angle = math.deg(math.acos(math.clamp(directions[1]:Dot(directions[#directions]), -1, 1)))
		expect.near(angle, boss.volley.spread, 1e-3)
	end)

	t.test("below half its health the boss is faster and fires more", function()
		local slow = brain.newEnemy("boss", Vector3.new(0, 3, 25), 0, ZERO_RANDOM :: any)
		slow.readyAt, slow.volleyAt = math.huge, math.huge
		local fast = brain.newEnemy("boss", Vector3.new(0, 3, 25), 0, ZERO_RANDOM :: any)
		fast.readyAt, fast.volleyAt = math.huge, math.huge
		local c = context(1, Vector3.new(0, 3, 0))
		brain.step(slow, c)
		c.healthFraction = 0.4
		brain.step(fast, c)
		expect.truthy(fast.position.Z < slow.position.Z)
		fast.volleyAt = 1
		local volley = brain.step(fast, c)
		expect.equal(#((volley and volley.directions) or {}), boss.volley.shotsFast)
	end)

	t.test("refuses a config with a typo", function()
		local function config(change)
			local result = table.clone(Balance.enemies) :: any
			result.melee = table.clone(result.melee)
			result.shooter = table.clone(result.shooter)
			change(result)
			return result
		end
		for _, change in {
			function(c) c.tickRate = 0 end,
			function(c) c.firstAttack = { min = 2, max = 1 } end,
			function(c) c.melee.speed = 0 end,
			function(c) c.melee.hitReach = 1 end,
			function(c) c.shooter.projectileSpeed = math.huge end,
			function(c) c.boss = nil end,
			function(c) c.boss = table.clone(c.boss); c.boss.fastBelow = 2 end,
			function(c) c.boss = table.clone(c.boss); c.boss.volley = table.clone(c.boss.volley); c.boss.volley.shots = 0 end,
		} do
			expect.truthy(EnemyBrain.validate(config(change)) ~= nil)
			expect.throws(function()
				EnemyBrain.new(config(change))
			end)
		end
	end)
end
