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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)

export type Kind = "melee" | "shooter"

export type Body = {
	kind: Kind,
	position: Vector3,
	readyAt: number, -- when it may attack next
	windupEnds: number?, -- melee: winding up until then
}

export type Bounds = { min: Vector3, max: Vector3 }

export type Context = {
	now: number,
	dt: number,
	target: Vector3,
	others: { Vector3 },
	bounds: Bounds,
}

export type Action = {
	kind: "windup" | "strike" | "fire",
	duration: number?,
	direction: Vector3?,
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
		return {
			kind = kind,
			position = position,
			readyAt = now + first.min + random:NextNumber() * (first.max - first.min),
			windupEnds = nil,
		}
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

	local function step(body: Body, context: Context): Action?
		if body.kind == "shooter" then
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
