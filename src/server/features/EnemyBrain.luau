--!strict
--[[
	What an enemy does in one tick: pure, no Instances, so it is easy to test
	and to change. The numbers are in Balance.enemies.

	  melee    walks to the player until within `reach`, then winds up for
	           `windup` seconds (the client shows it, so it can be dodged);
	           when the wind-up ends it reports "strike" and the caller hits
	           the player if they are still within `hitReach`. Then it waits
	           `cooldown`. It stands still while winding up.
	  shooter  keeps about `range` from the player (walks closer or backs
	           away) and reports "fire" with a direction every `fireEvery`.

	Every enemy keeps `separation` from the others and stays `wallMargin`
	inside its room. Heights are kept: enemies move on the floor plane.

	  EnemyBrain.new(config) / EnemyBrain.validate(config)
	  EnemyBrain.default                      from Balance.enemies
	  brain.newEnemy(kind, position, now, random) -> Body
	  brain.step(body, context) -> Action?
	      context = { now, dt, target: Vector3, others: { Vector3 },
	                  bounds: { min: Vector3, max: Vector3 } }
	      Action = { kind = "windup", duration } | { kind = "strike" }
	             | { kind = "fire", direction: Vector3 }
	             | { kind = "slamWindup", duration, center, radius }
	             | { kind = "slam", center, radius }
	             | { kind = "volley", directions: { Vector3 } }

	  boss     (decided 2026-12-10, numbers in Balance.enemies.boss) walks
	           slowly towards the player; when close it SLAMS: winds up for
	           slam.windup (a circle of slam.radius is shown around it), then
	           the caller hits the player if still inside. Every volley.every
	           it fires a fan of volley.shots shots. Below fastBelow of its
	           health (context.healthFraction) it is faster and attacks more
	           often (volley.shotsFast shots).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)

export type Kind = "melee" | "shooter" | "boss"

export type Body = {
	kind: Kind,
	position: Vector3,
	readyAt: number, -- when it may attack next (the boss: slam)
	windupEnds: number?, -- melee and boss: winding up until then
	volleyAt: number?, -- boss: next volley
	slamCenter: Vector3?, -- boss: where the slam lands
}

export type Bounds = { min: Vector3, max: Vector3 }

export type Context = {
	now: number,
	dt: number,
	target: Vector3,
	others: { Vector3 },
	bounds: Bounds,
	healthFraction: number?, -- the boss's health left, 0..1
}

export type Action = {
	kind: "windup" | "strike" | "fire" | "slamWindup" | "slam" | "volley",
	duration: number?,
	direction: Vector3?,
	center: Vector3?,
	radius: number?,
	directions: { Vector3 }?,
}

export type Brain = {
	read config: any,
	read newEnemy: (kind: Kind, position: Vector3, now: number, random: Random) -> Body,
	read step: (body: Body, context: Context) -> Action?,
}

local EnemyBrain = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function positive(value: unknown): boolean
	return isFinite(value) and (value :: number) > 0
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Returns nil if config is valid, otherwise the reason.
function EnemyBrain.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "enemies config must be a table"
	end
	local c = config :: any
	for _, key in { "tickRate", "separation", "wallMargin" } do
		if not positive(c[key]) then
			return `{key} must be a finite number > 0`
		end
	end
	local first = c.firstAttack
	if type(first) ~= "table" or not isFinite(first.min) or first.min < 0 or not isFinite(first.max) or first.max < first.min then
		return "firstAttack must have 0 <= min <= max"
	end
	local melee = c.melee
	if type(melee) ~= "table" then
		return "melee must be a table"
	end
	for _, key in { "speed", "reach", "windup", "hitReach", "cooldown", "damageFactor" } do
		if not positive(melee[key]) then
			return `melee.{key} must be a finite number > 0`
		end
	end
	if melee.hitReach < melee.reach then
		return "melee.hitReach must be at least melee.reach"
	end
	local shooter = c.shooter
	if type(shooter) ~= "table" then
		return "shooter must be a table"
	end
	for _, key in { "speed", "range", "fireEvery", "projectileSpeed", "projectileRadius", "projectileLifetime", "damageFactor" } do
		if not positive(shooter[key]) then
			return `shooter.{key} must be a finite number > 0`
		end
	end
	local boss = c.boss
	if type(boss) ~= "table" or type(boss.slam) ~= "table" or type(boss.volley) ~= "table" then
		return "boss, boss.slam and boss.volley must be tables"
	end
	for _, key in { "healthFactor", "damageFactor", "speed", "fastSpeedFactor", "fastCooldownFactor" } do
		if not positive(boss[key]) then
			return `boss.{key} must be a finite number > 0`
		end
	end
	if not isFinite(boss.fastBelow) or boss.fastBelow < 0 or boss.fastBelow > 1 then
		return "boss.fastBelow must be a number from 0 to 1"
	end
	for _, key in { "radius", "windup", "cooldown", "damageFactor" } do
		if not positive(boss.slam[key]) then
			return `boss.slam.{key} must be a finite number > 0`
		end
	end
	for _, key in { "every", "spread", "projectileSpeed", "projectileRadius", "projectileLifetime", "damageFactor" } do
		if not positive(boss.volley[key]) then
			return `boss.volley.{key} must be a finite number > 0`
		end
	end
	for _, key in { "shots", "shotsFast" } do
		local count = boss.volley[key]
		if not isFinite(count) or count < 1 or count % 1 ~= 0 then
			return `boss.volley.{key} must be a whole number >= 1`
		end
	end
	return nil
end

function EnemyBrain.new(config: any): Brain
	local problem = EnemyBrain.validate(config)
	if problem then
		error(`EnemyBrain.new: {problem}`, 2)
	end
	local melee = config.melee
	local shooter = config.shooter
	local separation: number = config.separation
	local margin: number = config.wallMargin

	local function newEnemy(kind: Kind, position: Vector3, now: number, random: Random): Body
		local first = config.firstAttack
		local body: Body = {
			kind = kind,
			position = position,
			readyAt = now + first.min + random:NextNumber() * (first.max - first.min),
			windupEnds = nil,
			volleyAt = nil,
			slamCenter = nil,
		}
		if kind == "boss" then
			-- A moment to see it arrive before it attacks.
			body.readyAt = now + first.max
			body.volleyAt = now + config.boss.volley.every / 2
		end
		return body
	end

	-- Moves `distance` along `direction` (flat), pushed away from the others
	-- and kept inside the room.
	local function move(body: Body, direction: Vector3, distance: number, context: Context)
		local step = Vector3.zero
		if direction.Magnitude > 1e-6 then
			step = direction.Unit * distance
		end
		for _, other in context.others do
			local away = flat(body.position - other)
			local gap = away.Magnitude
			if gap < separation then
				local push = if gap > 1e-6 then away.Unit else Vector3.new(1, 0, 0)
				step += push * math.min(separation - gap, separation * context.dt * 2)
			end
		end
		local bounds = context.bounds
		local next = body.position + flat(step)
		body.position = Vector3.new(
			math.clamp(next.X, bounds.min.X + margin, bounds.max.X - margin),
			body.position.Y,
			math.clamp(next.Z, bounds.min.Z + margin, bounds.max.Z - margin)
		)
	end

	local function stepMelee(body: Body, context: Context): Action?
		local toTarget = flat(context.target - body.position)
		local distance = toTarget.Magnitude
		local windupEnds = body.windupEnds
		if windupEnds then
			if context.now >= windupEnds then
				body.windupEnds = nil
				body.readyAt = context.now + melee.cooldown
				return { kind = "strike" }
			end
			return nil
		end
		if distance > melee.reach then
			move(body, toTarget, math.min(melee.speed * context.dt, distance - melee.reach * 0.8), context)
			return nil
		end
		move(body, Vector3.zero, 0, context)
		if context.now >= body.readyAt then
			body.windupEnds = context.now + melee.windup
			return { kind = "windup", duration = melee.windup }
		end
		return nil
	end

	local function stepShooter(body: Body, context: Context): Action?
		local toTarget = flat(context.target - body.position)
		local distance = toTarget.Magnitude
		local range: number = shooter.range
		if distance > range + 3 then
			move(body, toTarget, math.min(shooter.speed * context.dt, distance - range), context)
		elseif distance < range - 3 then
			move(body, -toTarget, shooter.speed * context.dt, context)
		else
			move(body, Vector3.zero, 0, context)
		end
		if context.now >= body.readyAt and distance <= range + 10 and distance > 1e-6 then
			body.readyAt = context.now + shooter.fireEvery
			-- Aimed at the player's centre, height included.
			return { kind = "fire", direction = (context.target - body.position).Unit }
		end
		return nil
	end

	-- `count` flat directions spread over `spread` degrees around `toward`.
	local function fan(toward: Vector3, count: number, spread: number): { Vector3 }
		local forward = if toward.Magnitude > 1e-6 then toward.Unit else Vector3.new(0, 0, -1)
		local result = {}
		for index = 1, count do
			local angle = if count == 1 then 0 else math.rad(-spread / 2 + spread * (index - 1) / (count - 1))
			table.insert(result, (CFrame.Angles(0, angle, 0):VectorToWorldSpace(forward)).Unit)
		end
		return result
	end

	local function stepBoss(body: Body, context: Context): Action?
		local boss = config.boss
		local fast = (context.healthFraction or 1) < boss.fastBelow
		local paceScale = if fast then boss.fastCooldownFactor else 1
		local windupEnds = body.windupEnds
		if windupEnds then
			if context.now >= windupEnds then
				body.windupEnds = nil
				body.readyAt = context.now + boss.slam.cooldown * paceScale
				return { kind = "slam", center = body.slamCenter, radius = boss.slam.radius }
			end
			return nil -- stands still while winding up
		end
		local toTarget = flat(context.target - body.position)
		local distance = toTarget.Magnitude
		local speed = boss.speed * (if fast then boss.fastSpeedFactor else 1)
		local closeEnough = boss.slam.radius * 0.6
		if distance > closeEnough then
			move(body, toTarget, math.min(speed * context.dt, distance - closeEnough), context)
		else
			move(body, Vector3.zero, 0, context)
		end
		local volleyAt = body.volleyAt
		if volleyAt and context.now >= volleyAt then
			body.volleyAt = context.now + boss.volley.every * paceScale
			local shots = if fast then boss.volley.shotsFast else boss.volley.shots
			return { kind = "volley", directions = fan(toTarget, shots, boss.volley.spread) }
		end
		if distance <= boss.slam.radius and context.now >= body.readyAt then
			body.windupEnds = context.now + boss.slam.windup
			body.slamCenter = body.position
			return {
				kind = "slamWindup",
				duration = boss.slam.windup,
				center = body.position,
				radius = boss.slam.radius,
			}
		end
		return nil
	end

	local function step(body: Body, context: Context): Action?
		if body.kind == "boss" then
			return stepBoss(body, context)
		elseif body.kind == "shooter" then
			return stepShooter(body, context)
		end
		return stepMelee(body, context)
	end

	return table.freeze({
		config = config,
		newEnemy = newEnemy,
		step = step,
	})
end

EnemyBrain.default = EnemyBrain.new(Balance.enemies)

return table.freeze(EnemyBrain)
