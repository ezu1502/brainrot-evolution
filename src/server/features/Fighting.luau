--!strict
--[[
	Fighting inside the Stages, run by the server: which Stage room each
	player is in, their private horde, and every strike.

	Rooms: about 10 times a second each character is tested against every
	room's box (WorldStages). Entering a room spawns a new horde for that
	player alone (Stages.hordeSize enemies at the room's spawns, health from
	Stages.enemyHealth); leaving it drops the horde. Nobody else sees it: the
	enemies exist only here and on the owner's client. (Step 4 will keep a
	defeated horde for the rest of the run.)

	Strikes: the client sends Strike(kind) when its own timer allows. The
	server checks the same timer (Shared.rules.Combat) and hits every enemy of
	that player within the strike's radius of the character, for
	Combat.damageOf(Power, kind). A strike in the void still counts (it is
	the player's choice). A strike asked for too early does not happen and is
	not queued. Network jitter: a strike up to SLACK seconds early is taken,
	but timed as if it came on time, so the pace never goes above the rule.

	Auto-clicker: while a player's auto-clicker is on, a light strike happens
	by itself whenever an enemy is in reach and the timer allows. It never
	strikes the void.

	Remotes, to the owner only:
	  StageState { stage = number?, enemies = { Enemy } }   on every room change
	  EnemiesHit { kind, auto, damage, hits = { { id, health } } }
	      health 0: defeated (and gone)
	and Strike(kind) from the client.

	Dependencies are injected so tests can drive it without a world:
	  net          { on(name, handler), send(name, player, payload) }
	  playerData   { get(player) -> data? }
	  rooms        () -> { [number]: Room }   (WorldStages.rooms)
	  players      () -> { Player }
	  positionOf   (player) -> Vector3?   nil with no living character
	  clock        () -> seconds, never jumps
	  random       Random
	  autoMode     (player) -> "off" | "free" | "op"
	  onHeartbeat  (callback(dt))
	  onPlayerLeft (callback(player))
	  log          (message)  reports a player's failure (optional: warn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Pacer = require(ReplicatedStorage.Shared.core.Pacer)
local Combat = require(ReplicatedStorage.Shared.rules.Combat)
local Stages = require(ReplicatedStorage.Shared.rules.Stages)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)
local WorldStages = require(script.Parent.Parent.platform.WorldStages)

type BigNum = BigNum.BigNum

export type Enemy = {
	id: number,
	kind: "melee",
	position: Vector3,
	health: BigNum,
	maxHealth: BigNum,
}

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
	},
	read rooms: () -> { [number]: WorldStages.Room },
	read players: () -> { Player },
	read positionOf: (player: Player) -> Vector3?,
	read clock: () -> number,
	read random: Random,
	read autoMode: (player: Player) -> string,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read log: ((message: string) -> ())?,
}

type Hit = { id: number, health: BigNum }

type State = {
	stage: number?,
	enemies: { [number]: Enemy },
	timer: Combat.Timer,
}

local ROOM_CHECKS_PER_SECOND = 10
-- How early a strike may arrive (network jitter) and still count.
local SLACK = 0.1

local Fighting = {}

Fighting.SLACK = SLACK

function Fighting.new(dependencies: Dependencies)
	local combat = Combat.default
	local stages = Stages.default
	local clock = dependencies.clock
	local states: { [Player]: State } = {}
	local nextId = 0
	local pacer = Pacer.new(ROOM_CHECKS_PER_SECOND, 1 / ROOM_CHECKS_PER_SECOND)
	local roomGuard = PerPlayer.new("stage room check", dependencies.log or warn)
	local autoGuard = PerPlayer.new("auto strike", dependencies.log or warn)

	local function stateOf(player: Player): State
		local existing = states[player]
		if existing then
			return existing
		end
		local created: State = { stage = nil, enemies = {}, timer = combat.newTimer() }
		states[player] = created
		return created
	end

	local function sendStage(player: Player, state: State)
		local list: { Enemy } = {}
		for _, enemy in state.enemies do
			table.insert(list, table.clone(enemy))
		end
		table.sort(list, function(a: Enemy, b: Enemy): boolean
			return a.id < b.id
		end)
		dependencies.net.send("StageState", player, { stage = state.stage, enemies = list })
	end

	-- A new horde at the room's spawns, in a random order.
	local function spawnHorde(state: State, room: WorldStages.Room)
		table.clear(state.enemies)
		local spawns = table.clone(room.spawns)
		for index = #spawns, 2, -1 do
			local other = dependencies.random:NextInteger(1, index)
			spawns[index], spawns[other] = spawns[other], spawns[index]
		end
		local size = math.min(stages.hordeSize(dependencies.random), #spawns)
		local health = stages.enemyHealth(room.index)
		for index = 1, size do
			nextId += 1
			state.enemies[nextId] = {
				id = nextId,
				kind = "melee",
				position = spawns[index],
				health = health,
				maxHealth = health,
			}
		end
	end

	local function roomAt(position: Vector3?): WorldStages.Room?
		if position == nil then
			return nil
		end
		for _, room in dependencies.rooms() do
			if Pads.contains(room.volume, room.size, position) then
				return room
			end
		end
		return nil
	end

	local feature = {}

	-- Looks at every player now; handles the ones who changed rooms.
	function feature.check()
		for _, player in dependencies.players() do
			roomGuard.run(player, function()
				local room = roomAt(dependencies.positionOf(player))
				local stage = if room then room.index else nil
				local state = states[player]
				if (state and state.stage) == stage then
					return
				end
				local current = stateOf(player)
				current.stage = stage
				if room then
					spawnHorde(current, room)
				else
					table.clear(current.enemies)
				end
				sendStage(player, current)
			end)
		end
	end

	function feature.stageOf(player: Player): number?
		local state = states[player]
		return if state then state.stage else nil
	end

	-- The enemies of a player, by id (read only; for tests and later steps).
	function feature.enemiesOf(player: Player): { [number]: Enemy }
		local state = states[player]
		return if state then state.enemies else {}
	end

	local function anyInReach(state: State, center: Vector3): boolean
		for _, enemy in state.enemies do
			if combat.reaches(center, enemy.position) then
				return true
			end
		end
		return false
	end

	-- Hits every enemy in reach; tells the owner if anything was hit.
	local function land(player: Player, state: State, kind: Combat.Kind, center: Vector3, auto: boolean)
		local data = dependencies.playerData.get(player)
		if data == nil then
			return
		end
		local damage = combat.damageOf(Stats.powerOf(data), kind)
		local hits: { Hit } = {}
		for id, enemy in state.enemies do
			if combat.reaches(center, enemy.position) then
				enemy.health = BigNum.subOrZero(enemy.health, damage)
				table.insert(hits, { id = id, health = enemy.health })
				if BigNum.isZero(enemy.health) then
					state.enemies[id] = nil
				end
			end
		end
		if #hits > 0 then
			table.sort(hits, function(a: Hit, b: Hit): boolean
				return a.id < b.id
			end)
			dependencies.net.send("EnemiesHit", player, { kind = kind, auto = auto, damage = damage, hits = hits })
		end
	end

	-- A strike the player asked for; returns whether it happened.
	function feature.strike(player: Player, kind: Combat.Kind): boolean
		local state = states[player]
		if not state or state.stage == nil then
			return false -- strikes only exist inside a Stage
		end
		local center = dependencies.positionOf(player)
		if center == nil then
			return false
		end
		local now = clock()
		local at: number
		if combat.canStrike(state.timer, kind, now) then
			at = now
		elseif combat.canStrike(state.timer, kind, now + SLACK) then
			at = now + SLACK
		else
			return false
		end
		state.timer = combat.afterStrike(state.timer, kind, at)
		land(player, state, kind, center, false)
		return true
	end

	-- The auto-clickers' light strikes, for everyone whose time has come.
	function feature.autoStrikes()
		for player, state in states do
			if state.stage == nil or next(state.enemies) == nil or dependencies.autoMode(player) == "off" then
				continue
			end
			autoGuard.run(player, function()
				local center = dependencies.positionOf(player)
				local now = clock()
				if center and combat.canStrike(state.timer, "light", now) and anyInReach(state, center) then
					state.timer = combat.afterStrike(state.timer, "light", now)
					land(player, state, "light", center, true)
				end
			end)
		end
	end

	function feature.init()
		dependencies.net.on("Strike", function(player: Player, kind: Combat.Kind)
			feature.strike(player, kind)
		end)
		dependencies.onPlayerLeft(function(player: Player)
			states[player] = nil
		end)
	end

	function feature.start()
		dependencies.onHeartbeat(function(dt: number)
			if pacer.step(dt) > 0 then
				feature.check()
			end
			feature.autoStrikes()
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Fighting)
