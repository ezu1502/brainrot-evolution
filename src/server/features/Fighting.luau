--!strict
--[[
	Fighting inside the Stages, run by the server: which Stage room each
	player is in, their private horde, every strike, the enemies' attacks, the
	player's health and death.

	Rooms: about 10 times a second each character is tested against every
	room's box (WorldStages). Entering a room spawns a new horde for that
	player alone (Stages.hordeSize enemies, each a melee or a shooter, at the
	room's spawns); leaving drops it (a horde left alive starts over). Nobody
	else sees it: the enemies exist only here and on the owner's client.

	The run (Shared.rules.Journey): entering Stage 1 from the plaza starts a
	run and fills the health. Defeating every enemy of Stage N clears it for
	this run (it stays empty until the next run) and opens Stage N + 1; the
	highest Stage ever cleared is saved. A room the run has not opened gives
	nothing: no horde, no pads (a character can be moved by its own client,
	so the order is checked here, never trusted). The Return Pads of a Stage
	cleared in this run pay that Stage's Trophies times the pad's multiplier
	(paid pads ask Entitlements "returnPad2x" / "returnPad10x"), end the run
	and send the player to the plaza's spawn. Walking back to the plaza or
	dying and choosing Return also end the run, losing nothing.

	Strikes: the client sends Strike(kind) when its own timer allows. The
	server checks the same timer (Shared.rules.Combat) and hits every enemy
	within reach of the character, for Combat.damageOf(Power, kind). A strike
	into the void still counts. Too early: it does not happen and is not
	queued. Network jitter: up to SLACK early is taken, timed at the first
	moment it was allowed (never later: on-time strikes that arrive a little
	early are never refused because of an earlier one; never sooner: the pace
	never goes above the rule).
	Every strike made (void included) restarts the health recovery delay.

	Auto-clicker: while it is on, a light strike happens by itself whenever an
	enemy is in reach and the timer allows. It never strikes the void, so it
	never holds back the recovery.

	Enemies (server/features/EnemyBrain, Balance.enemies) chase the player
	inside the room and never leave it. Melee ones wind up (shown to the
	client) and hit if the player is still close; shooters fire shots that
	fly straight and can be dodged. Damage: Stages.enemyDamage(stage) times
	the kind's damageFactor. Outside the room nothing hurts.

	Bosses (decided 2026-12-10; behaviour in EnemyBrain, numbers in
	Balance.enemies.boss): in a boss Stage with a horde, the boss appears at
	the room's BossSpawn once the horde is down (alone: from the start). It
	has healthFactor x a common enemy's health, slams an area (shown first)
	and fires fans of shots. The Stage is cleared only with the boss down;
	defeating it pays Stages.bossReward at once (no trip back). Clear this
	Stage after dying clears the Stage but pays no boss reward.

	Health (Shared.rules.Health): max = 0.7 x Power, at least 50; recovers
	15%/s from 1.5 s after the last strike. At zero the player dies: the
	character is held in place and the client shows "You Died!". The choice
	(DeathChoice) is:
	  return  back to the spawn (a new character); the horde is dropped
	  revive  (paid) back on the spot with full health; the horde stays and
	          waits REVIVE_GRACE seconds before attacking again
	  clear   (paid) the rest of the horde is defeated, then revive
	Paid choices ask Entitlements ("revive", "clearStage"): free only in the
	test experience until monetization.

	Remotes, to the owner only:
	  StageState      { stage = number?, enemies = { Enemy }, cleared }  on
	                  room changes (and when a horde is cleared by a choice)
	  JourneyState    { active, cleared = { stage } }   when the run changes
	  StageCleared    { stage, trophies, nextStage? }
	  TrophiesCollected { stage, amount, multiplier }
	  BossSpawned     { enemy = Enemy }
	  BossDefeated    { stage, amount }   the boss reward, already paid
	  EnemiesHit      { kind, auto, damage, hits = { { id, health } } }
	  EnemiesMoved    { { id, position } }   at MOVE_SEND_RATE while moving
	  EnemyAction     { id, action = "windup", duration }
	                  { id, action = "slam", duration, center, radius }
	  ProjectileFired { id, from, velocity, lifetime }
	  PlayerHit       { damage, projectile = number? }
	  HealthState     { health, max, regenerating, dead }
	and Strike(kind), DeathChoice(choice) from the client.

	Dependencies are injected so tests can drive it without a world:
	  net           { on(name, handler), send(name, player, payload) }
	  playerData    { get(player) -> data?, update(player, mutator) -> boolean }
	  rooms         () -> { [number]: Room }   (WorldStages.rooms)
	  players       () -> { Player }
	  positionOf    (player) -> Vector3?   nil with no living character
	  clock         () -> seconds, never jumps
	  random        Random
	  autoMode      (player) -> "off" | "free" | "op"
	  entitlements  { has(player, name) -> boolean }
	  useCredit     (player, key) -> boolean   (optional, Phase 9) takes one
	                purchase credit ("revive", "clearStage") if there is one
	  offerPurchase (player, key)    (optional, Phase 9) a paid choice with no
	                free access and no credit: the client opens the purchase
	  hold          (player, held)   freezes / frees the character (death)
	  respawn       (player)         a new character at the spawn
	  toSpawn       (player)         the same character, moved to the spawn
	  brain         EnemyBrain (optional: EnemyBrain.default; tests pass others)
	  stages        Stages rules (optional: Stages.default; tests pass others)
	  onHeartbeat   (callback(dt))
	  onPlayerLeft  (callback(player))
	  log           (message)  reports a player's failure (optional: warn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Pacer = require(ReplicatedStorage.Shared.core.Pacer)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Combat = require(ReplicatedStorage.Shared.rules.Combat)
local Health = require(ReplicatedStorage.Shared.rules.Health)
local Stages = require(ReplicatedStorage.Shared.rules.Stages)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)
local WorldStages = require(script.Parent.Parent.platform.WorldStages)
local Journey = require(ReplicatedStorage.Shared.rules.Journey)
local EnemyBrain = require(script.Parent.EnemyBrain)

type BigNum = BigNum.BigNum

export type Enemy = {
	id: number,
	kind: EnemyBrain.Kind,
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
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read rooms: () -> { [number]: WorldStages.Room },
	read players: () -> { Player },
	read positionOf: (player: Player) -> Vector3?,
	read clock: () -> number,
	read random: Random,
	read autoMode: (player: Player) -> string,
	read entitlements: {
		read has: (player: Player, entitlement: string) -> boolean,
	},
	read useCredit: ((player: Player, key: string) -> boolean)?,
	read offerPurchase: ((player: Player, key: string) -> ())?,
	read hold: (player: Player, held: boolean) -> (),
	read respawn: (player: Player) -> (),
	read toSpawn: (player: Player) -> (),
	read brain: EnemyBrain.Brain?,
	read stages: Stages.Rules?,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read log: ((message: string) -> ())?,
}

type Hit = { id: number, health: BigNum }

type Foe = {
	id: number,
	health: BigNum,
	maxHealth: BigNum,
	body: EnemyBrain.Body,
}

type Shot = { position: Vector3, velocity: Vector3, expires: number, radius: number, damageFactor: number }

type State = {
	journey: Journey.Journey,
	stage: number?,
	room: WorldStages.Room?,
	foes: { [number]: Foe },
	shots: { [number]: Shot },
	timer: Combat.Timer,
	health: BigNum,
	maxHealth: BigNum,
	lastStrike: number?,
	dead: boolean,
	moved: boolean,
	healthSentAt: number,
	healthChanged: boolean,
	bossPending: boolean, -- a boss comes once the horde is down
}

local ROOM_CHECKS_PER_SECOND = 10
-- How early a strike may arrive (network jitter) and still count.
-- 0.2 s covers a bad mobile connection's jitter (two strikes arriving up to
-- 0.2 s closer than sent); timing them at their first allowed moment keeps
-- the pace within the rule anyway (measured 2026-12-10).
local SLACK = 0.2
-- Enemy positions are sent at most this many times a second.
local MOVE_SEND_RATE = 10
-- Health changes from recovery are sent at most this often (hits: at once).
local HEALTH_SEND_INTERVAL = 0.2
-- After a revive, the horde waits this long before attacking.
local REVIVE_GRACE = 1.5

local Fighting = {}

Fighting.SLACK = SLACK
Fighting.REVIVE_GRACE = REVIVE_GRACE
-- Seconds between two offers of a paid Return Pad's pass to one player.
Fighting.OFFER_EVERY = 8

function Fighting.new(dependencies: Dependencies)
	local combat = Combat.default
	local health = Health.default
	local stages = dependencies.stages or Stages.default
	local brain = dependencies.brain or EnemyBrain.default
	local enemyConfig = brain.config
	local clock = dependencies.clock
	local states: { [Player]: State } = {}
	local padOffers: { [Player]: number } = {}
	local nextId = 0
	local roomPacer = Pacer.new(ROOM_CHECKS_PER_SECOND, 1 / ROOM_CHECKS_PER_SECOND)
	local tickPacer = Pacer.new(enemyConfig.tickRate, 1 / enemyConfig.tickRate)
	local movePacer = Pacer.new(MOVE_SEND_RATE, 1 / MOVE_SEND_RATE)
	local tickLength = 1 / enemyConfig.tickRate
	local roomGuard = PerPlayer.new("stage room check", dependencies.log or warn)
	local tickGuard = PerPlayer.new("fight tick", dependencies.log or warn)

	local function newId(): number
		nextId += 1
		return nextId
	end

	local function stateOf(player: Player): State
		local existing = states[player]
		if existing then
			return existing
		end
		local created: State = {
			journey = Journey.new(),
			stage = nil,
			room = nil,
			foes = {},
			shots = {},
			timer = combat.newTimer(),
			health = BigNum.ZERO,
			maxHealth = BigNum.ZERO,
			lastStrike = nil,
			dead = false,
			moved = false,
			healthSentAt = -math.huge,
			healthChanged = false,
			bossPending = false,
		}
		states[player] = created
		return created
	end

	-- Max health: from the Power, times the Max Health Upgrade.
	local function maxHealthOf(player: Player): BigNum
		local data = dependencies.playerData.get(player)
		if data == nil then
			return health.maxOf(BigNum.ZERO)
		end
		return BigNum.mul(health.maxOf(Stats.powerOf(data)), BigNum.fromNumber(Stats.healthFactorOf(data)))
	end

	-- The light strike's wait (Attack Speed Upgrade); nil: the rule's own.
	local function lightCooldownOf(player: Player): number?
		local data = dependencies.playerData.get(player)
		return if data then Stats.lightCooldownOf(data) else nil
	end

	-- A reward in Trophies times the Trophy Bonus Upgrade.
	local function rewardFor(player: Player, amount: BigNum): BigNum
		local data = dependencies.playerData.get(player)
		return if data then Stats.trophyRewardOf(data, amount) else amount
	end

	local function asEnemy(foe: Foe): Enemy
		return {
			id = foe.id,
			kind = foe.body.kind,
			position = foe.body.position,
			health = foe.health,
			maxHealth = foe.maxHealth,
		}
	end

	local function sendStage(player: Player, state: State)
		local list: { Enemy } = {}
		for _, foe in state.foes do
			table.insert(list, asEnemy(foe))
		end
		table.sort(list, function(a: Enemy, b: Enemy): boolean
			return a.id < b.id
		end)
		local stage = state.stage
		dependencies.net.send("StageState", player, {
			stage = stage,
			enemies = list,
			cleared = stage ~= nil and state.journey.isCleared(stage),
		})
	end

	local function sendJourney(player: Player, state: State)
		dependencies.net.send("JourneyState", player, {
			active = state.journey.active(),
			cleared = state.journey.cleared(),
		})
	end

	-- Ends the run: out of any Stage, nothing left behind.
	local function endRun(player: Player, state: State)
		state.journey.finish()
		state.stage = nil
		state.room = nil
		table.clear(state.foes)
		table.clear(state.shots)
		sendStage(player, state)
		sendJourney(player, state)
	end

	-- The horde of the player's Stage is gone: the Stage is cleared for this
	-- run, the next one opens and the record is saved.
	-- Set below, once the boss can be built.
	local summonBoss: (player: Player, state: State) -> ()

	local function clearIfDone(player: Player, state: State)
		local stage = state.stage
		if stage == nil or next(state.foes) ~= nil or state.journey.isCleared(stage) then
			return
		end
		if state.bossPending then
			summonBoss(player, state) -- the horde is down: now the boss
			return
		end
		state.journey.clear(stage)
		table.clear(state.shots)
		-- Refused (data not ready): the run still knows; the record waits for
		-- the next clear.
		dependencies.playerData.update(player, function(draft: any)
			Stats.setHighestStageCleared(draft, stages.highestAfterClear(Stats.highestStageClearedOf(draft), stage))
		end, Stats.SECTIONS)
		local nextStage = if dependencies.rooms()[stage + 1] then stage + 1 else nil
		dependencies.net.send("StageCleared", player, {
			stage = stage,
			trophies = rewardFor(player, stages.trophiesOf(stage)),
			nextStage = nextStage,
		})
		sendJourney(player, state)
	end

	-- Standing on a Return Pad of a Stage cleared in this run: pays and sends
	-- the player to the spawn. Returns whether it did.
	local function tryReturnPad(player: Player, state: State, room: WorldStages.Room, position: Vector3): boolean
		if not state.journey.isCleared(room.index) then
			return false
		end
		for _, pad in room.returnPads or {} do
			if not Pads.contains(pad.zone, pad.size, position) then
				continue
			end
			local passKey = `returnPad{pad.multiplier}x`
			if pad.paid and not dependencies.entitlements.has(player, passKey) then
				-- Phase 9: the client opens the pass's purchase, at most once
				-- every OFFER_EVERY seconds while standing there.
				local offer = dependencies.offerPurchase
				local now = dependencies.clock()
				if offer and now - (padOffers[player] or -math.huge) >= Fighting.OFFER_EVERY then
					padOffers[player] = now
					offer(player, passKey)
				end
				return false
			end
			local amount = rewardFor(player, stages.rewardOf(room.index, pad.multiplier))
			local paid = dependencies.playerData.update(player, function(draft: any)
				Stats.addTrophies(draft, amount)
			end, Stats.SECTIONS)
			if not paid then
				return false -- data not ready: the pad works again in a moment
			end
			endRun(player, state)
			dependencies.net.send("TrophiesCollected", player, {
				stage = room.index,
				amount = amount,
				multiplier = pad.multiplier,
			})
			dependencies.toSpawn(player)
			return true
		end
		return false
	end

	local function regenerating(state: State, now: number): boolean
		if state.dead or BigNum.gte(state.health, state.maxHealth) then
			return false
		end
		local last = state.lastStrike
		return last == nil or now - last >= Balance.health.regenDelay
	end

	local function sendHealth(player: Player, state: State)
		local now = clock()
		state.healthSentAt = now
		state.healthChanged = false
		dependencies.net.send("HealthState", player, {
			health = state.health,
			max = state.maxHealth,
			regenerating = regenerating(state, now),
			dead = state.dead,
		})
	end

	-- A new horde at the room's spawns, in a random order.
	local function bossBody(room: WorldStages.Room): Foe
		local health = BigNum.mul(stages.enemyHealth(room.index), BigNum.fromNumber(enemyConfig.boss.healthFactor))
		local at = room.bossSpawn or room.volume.Position
		local id = newId()
		return {
			id = id,
			health = health,
			maxHealth = health,
			body = brain.newEnemy("boss", Vector3.new(at.X, room.spawns[1] and room.spawns[1].Y or at.Y, at.Z), clock(), dependencies.random),
		}
	end

	summonBoss = function(player: Player, state: State)
		local room = state.room
		state.bossPending = false
		if room == nil then
			return
		end
		local foe = bossBody(room)
		state.foes[foe.id] = foe
		dependencies.net.send("BossSpawned", player, { enemy = asEnemy(foe) })
	end

	local function spawnHorde(state: State, room: WorldStages.Room)
		table.clear(state.foes)
		table.clear(state.shots)
		local boss = stages.bossOf(room.index)
		state.bossPending = boss ~= nil and boss.horde
		if boss and not boss.horde then
			local foe = bossBody(room)
			state.foes[foe.id] = foe
			return
		end
		local random = dependencies.random
		local spawns = table.clone(room.spawns)
		for index = #spawns, 2, -1 do
			local other = random:NextInteger(1, index)
			spawns[index], spawns[other] = spawns[other], spawns[index]
		end
		local size = math.min(stages.hordeSize(random), #spawns)
		local enemyHealth = stages.enemyHealth(room.index)
		local now = clock()
		for index = 1, size do
			local id = newId()
			state.foes[id] = {
				id = id,
				health = enemyHealth,
				maxHealth = enemyHealth,
				body = brain.newEnemy(stages.enemyKind(random), spawns[index], now, random),
			}
		end
	end

	local function boundsOf(room: WorldStages.Room): EnemyBrain.Bounds
		local half = room.size / 2
		local center = room.volume.Position
		return { min = center - half, max = center + half }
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
				local existing = states[player]
				if existing and existing.dead then
					return -- held in place until they choose
				end
				local position = dependencies.positionOf(player)
				local room = roomAt(position)
				if existing and position then
					-- Back in the plaza on foot: the run ends.
					if room == nil and existing.journey.active() and not WorldStages.inRoute(dependencies.rooms(), position) then
						endRun(player, existing)
						return
					end
					if room and existing.stage == room.index and tryReturnPad(player, existing, room, position) then
						return
					end
				end
				-- Only a room this run has opened counts.
				local stage: number? = nil
				if room then
					local open = if existing then existing.journey.canEnter(room.index) else Journey.new().canEnter(room.index)
					stage = if open then room.index else nil
				end
				if (existing and existing.stage) == stage then
					return
				end
				local state = stateOf(player)
				state.stage = stage
				state.room = if stage then room else nil
				table.clear(state.shots)
				if stage and room then
					local starting = not state.journey.active()
					state.journey.enter(stage)
					if state.journey.isCleared(stage) then
						table.clear(state.foes)
					else
						spawnHorde(state, room)
					end
					state.maxHealth = maxHealthOf(player)
					if starting then
						state.health = state.maxHealth
						state.lastStrike = nil
					end
					sendStage(player, state)
					sendHealth(player, state)
					if starting then
						sendJourney(player, state)
					end
				else
					table.clear(state.foes)
					sendStage(player, state)
				end
			end)
		end
	end

	function feature.stageOf(player: Player): number?
		local state = states[player]
		return if state then state.stage else nil
	end

	-- The enemies of a player, by id (copies; for tests and later steps).
	function feature.enemiesOf(player: Player): { [number]: Enemy }
		local result: { [number]: Enemy } = {}
		local state = states[player]
		if state then
			for id, foe in state.foes do
				result[id] = asEnemy(foe)
			end
		end
		return result
	end

	function feature.healthOf(player: Player): (BigNum?, BigNum?)
		local state = states[player]
		if not state or state.stage == nil then
			return nil, nil
		end
		return state.health, state.maxHealth
	end

	-- Starts a run at a Stage the player is being teleported to: full health,
	-- the run told to the client. Refused on a run or dead.
	function feature.beginAt(player: Player, stage: number): boolean
		local state = stateOf(player)
		if state.dead or state.journey.active() then
			return false
		end
		state.journey.startAt(stage)
		state.maxHealth = maxHealthOf(player)
		state.health = state.maxHealth
		state.lastStrike = nil
		sendJourney(player, state)
		return true
	end

	-- Whether the player is on a run (Rebirth and TELEPORT wait until it ends).
	function feature.inJourney(player: Player): boolean
		local state = states[player]
		return state ~= nil and state.journey.active()
	end

	function feature.isDead(player: Player): boolean
		local state = states[player]
		return state ~= nil and state.dead
	end

	local function anyInReach(state: State, center: Vector3): boolean
		for _, foe in state.foes do
			if combat.reaches(center, foe.body.position) then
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
		local damage = BigNum.mul(combat.damageOf(Stats.powerOf(data), kind), BigNum.fromNumber(Stats.damageFactorOf(data)))
		local hits: { Hit } = {}
		local bossDown = false
		for id, foe in state.foes do
			if combat.reaches(center, foe.body.position) then
				foe.health = BigNum.subOrZero(foe.health, damage)
				table.insert(hits, { id = id, health = foe.health })
				if BigNum.isZero(foe.health) then
					state.foes[id] = nil
					if foe.body.kind == "boss" then
						bossDown = true
					end
				end
			end
		end
		if bossDown then
			local stage = state.stage :: number
			local amount = rewardFor(player, stages.bossReward(stage))
			-- Refused (data not ready): lost, like a click; it is shown anyway
			-- only when paid.
			if dependencies.playerData.update(player, function(draft: any)
				Stats.addTrophies(draft, amount)
			end, Stats.SECTIONS) then
				dependencies.net.send("BossDefeated", player, { stage = stage, amount = amount })
			end
		end
		if #hits > 0 then
			table.sort(hits, function(a: Hit, b: Hit): boolean
				return a.id < b.id
			end)
			dependencies.net.send("EnemiesHit", player, { kind = kind, auto = auto, damage = damage, hits = hits })
			clearIfDone(player, state)
		end
	end

	-- A strike the player asked for; returns whether it happened.
	function feature.strike(player: Player, kind: Combat.Kind): boolean
		local state = states[player]
		if not state or state.stage == nil or state.dead then
			return false -- strikes only exist inside a Stage, alive
		end
		local center = dependencies.positionOf(player)
		if center == nil then
			return false
		end
		local now = clock()
		local light = lightCooldownOf(player)
		local at: number
		if combat.canStrike(state.timer, kind, now, light) then
			at = now
		elseif combat.canStrike(state.timer, kind, now + SLACK, light) then
			at = combat.readyAt(state.timer, kind, light)
		else
			return false
		end
		state.timer = combat.afterStrike(state.timer, kind, at)
		state.lastStrike = now
		land(player, state, kind, center, false)
		return true
	end

	local function die(player: Player, state: State)
		state.dead = true
		table.clear(state.shots)
		for _, foe in state.foes do
			foe.body.windupEnds = nil
		end
		dependencies.hold(player, true)
		sendHealth(player, state)
	end

	local function hurt(player: Player, state: State, factor: number, projectile: number?)
		local stage = state.stage
		if stage == nil or state.dead then
			return
		end
		local damage = BigNum.mul(stages.enemyDamage(stage), BigNum.fromNumber(factor))
		state.health = BigNum.subOrZero(state.health, damage)
		dependencies.net.send("PlayerHit", player, { damage = damage, projectile = projectile })
		if BigNum.isZero(state.health) then
			die(player, state)
		else
			sendHealth(player, state)
		end
	end

	-- Back on the spot with full health; the horde waits a moment.
	local function revive(player: Player, state: State)
		local now = clock()
		state.dead = false
		state.health = state.maxHealth
		state.lastStrike = nil
		for _, foe in state.foes do
			foe.body.readyAt = math.max(foe.body.readyAt, now + REVIVE_GRACE)
			foe.body.windupEnds = nil
		end
		dependencies.hold(player, false)
		sendHealth(player, state)
	end

	-- A paid choice (Phase 9): free access (the test experience), else one
	-- purchase credit; with neither, the client is asked to open the purchase.
	local function paidChoice(player: Player, key: string): boolean
		if dependencies.entitlements.has(player, key) then
			return true
		end
		local useCredit = dependencies.useCredit
		if useCredit and useCredit(player, key) then
			return true
		end
		local offer = dependencies.offerPurchase
		if offer then
			offer(player, key)
		end
		return false
	end

	-- The player's choice on the "You Died!" screen; returns whether it was
	-- applied.
	function feature.choose(player: Player, choice: string): boolean
		local state = states[player]
		if not state or not state.dead then
			return false
		end
		if choice == "return" then
			state.dead = false
			dependencies.hold(player, false)
			sendHealth(player, state)
			endRun(player, state)
			dependencies.respawn(player)
			return true
		elseif choice == "revive" then
			if not paidChoice(player, "revive") then
				return false
			end
			revive(player, state)
			return true
		elseif choice == "clear" then
			if not paidChoice(player, "clearStage") then
				return false
			end
			table.clear(state.foes)
			state.bossPending = false -- the boss goes too, with no reward
			sendStage(player, state)
			revive(player, state)
			clearIfDone(player, state)
			return true
		end
		return false
	end

	-- A shot flying straight from `from`; `kind` gives its speed, size and
	-- lifetime.
	local function fire(player: Player, state: State, from: Vector3, direction: Vector3, kind: any, damageFactor: number, now: number)
		local shotId = newId()
		local velocity = direction * kind.projectileSpeed
		state.shots[shotId] = {
			position = from,
			velocity = velocity,
			expires = now + kind.projectileLifetime,
			radius = kind.projectileRadius,
			damageFactor = damageFactor,
		}
		dependencies.net.send("ProjectileFired", player, {
			id = shotId,
			from = from,
			velocity = velocity,
			lifetime = kind.projectileLifetime,
		})
	end

	-- One AI tick of a player's fight.
	local function tick(player: Player, state: State, now: number, dt: number)
		local room = state.room
		local target = dependencies.positionOf(player)
		if room == nil or target == nil then
			return
		end
		-- Max health follows the Power and the Upgrade; recovery after the delay.
		if dependencies.playerData.get(player) then
			state.maxHealth = maxHealthOf(player)
		end
		local before = state.health
		local last = state.lastStrike
		state.health = health.regenerate(state.health, state.maxHealth, dt, if last then now - last else nil)
		if not BigNum.eq(before, state.health) then
			state.healthChanged = true
		end

		local bounds = boundsOf(room)
		local positions: { [number]: Vector3 } = {}
		for id, foe in state.foes do
			positions[id] = foe.body.position
		end
		for id, foe in state.foes do
			local others = {}
			for otherId, position in positions do
				if otherId ~= id then
					table.insert(others, position)
				end
			end
			local from = foe.body.position
			local fraction = BigNum.toNumber(BigNum.div(foe.health, foe.maxHealth))
			local action = brain.step(foe.body, {
				now = now,
				dt = dt,
				target = target,
				others = others,
				bounds = bounds,
				healthFraction = fraction,
			})
			positions[id] = foe.body.position
			if foe.body.position ~= from then
				state.moved = true
			end
			if action then
				if action.kind == "windup" then
					dependencies.net.send("EnemyAction", player, { id = id, action = "windup", duration = action.duration })
				elseif action.kind == "strike" then
					local gap = Vector3.new(target.X - foe.body.position.X, 0, target.Z - foe.body.position.Z).Magnitude
					if gap <= enemyConfig.melee.hitReach then
						hurt(player, state, enemyConfig.melee.damageFactor, nil)
					end
				elseif action.kind == "fire" and action.direction then
					local shooter = enemyConfig.shooter
					fire(player, state, foe.body.position, action.direction, shooter, shooter.damageFactor, now)
				elseif action.kind == "volley" and action.directions then
					local volley = enemyConfig.boss.volley
					for _, direction in action.directions do
						fire(player, state, foe.body.position, direction, volley, enemyConfig.boss.damageFactor * volley.damageFactor, now)
					end
				elseif action.kind == "slamWindup" then
					dependencies.net.send("EnemyAction", player, {
						id = id,
						action = "slam",
						duration = action.duration,
						center = action.center,
						radius = action.radius,
					})
				elseif action.kind == "slam" and action.center and action.radius then
					local gap = Vector3.new(target.X - action.center.X, 0, target.Z - action.center.Z).Magnitude
					if gap <= action.radius then
						hurt(player, state, enemyConfig.boss.damageFactor * enemyConfig.boss.slam.damageFactor, nil)
					end
				end
			end
			if state.dead then
				return
			end
		end

		-- Shots fly straight; one hits when its path passes close enough.
		for shotId, shot in state.shots do
			local from = shot.position
			local to = from + shot.velocity * dt
			local path = to - from
			local length = path.Magnitude
			local along = if length > 0 then math.clamp((target - from):Dot(path) / (length * length), 0, 1) else 0
			local closest = from + path * along
			if (target - closest).Magnitude <= shot.radius then
				state.shots[shotId] = nil
				hurt(player, state, shot.damageFactor, shotId)
				if state.dead then
					return
				end
			elseif now >= shot.expires or not Pads.contains(room.volume, room.size, to) then
				state.shots[shotId] = nil
			else
				shot.position = to
			end
		end

		if state.healthChanged and now - state.healthSentAt >= HEALTH_SEND_INTERVAL then
			sendHealth(player, state)
		end
	end

	local function sendMoves()
		for player, state in states do
			if not state.moved or state.stage == nil then
				continue
			end
			state.moved = false
			local list = {}
			for id, foe in state.foes do
				table.insert(list, { id = id, position = foe.body.position })
			end
			dependencies.net.send("EnemiesMoved", player, list)
		end
	end

	-- Every fight one tick forward (enemies, shots, health).
	function feature.step(dt: number)
		local now = clock()
		for player, state in states do
			if state.stage == nil or state.dead then
				continue
			end
			tickGuard.run(player, function()
				tick(player, state, now, dt)
			end)
		end
	end

	-- The auto-clickers' light strikes, for everyone whose time has come.
	function feature.autoStrikes()
		for player, state in states do
			if state.stage == nil or state.dead or next(state.foes) == nil or dependencies.autoMode(player) == "off" then
				continue
			end
			tickGuard.run(player, function()
				local center = dependencies.positionOf(player)
				local now = clock()
				if center and combat.canStrike(state.timer, "light", now, lightCooldownOf(player)) and anyInReach(state, center) then
					state.timer = combat.afterStrike(state.timer, "light", now)
					state.lastStrike = now
					land(player, state, "light", center, true)
				end
			end)
		end
	end

	function feature.init()
		dependencies.net.on("Strike", function(player: Player, kind: Combat.Kind)
			feature.strike(player, kind)
		end)
		dependencies.net.on("DeathChoice", function(player: Player, choice: string)
			feature.choose(player, choice)
		end)
		dependencies.onPlayerLeft(function(player: Player)
			states[player] = nil
			padOffers[player] = nil
		end)
	end

	function feature.start()
		dependencies.onHeartbeat(function(dt: number)
			if roomPacer.step(dt) > 0 then
				feature.check()
			end
			for _ = 1, tickPacer.step(dt) do
				feature.step(tickLength)
			end
			if movePacer.step(dt) > 0 then
				sendMoves()
			end
			feature.autoStrikes()
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Fighting)
