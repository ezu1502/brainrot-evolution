--!strict
--[[
	Fighting on the client: input -> own timer -> send -> show.

	The server says which Stage the player is in and what their horde is
	(StageState), what each strike hit (EnemiesHit), where the enemies are
	(EnemiesMoved), their wind-ups and shots, the hits the player takes and
	the player's health (HealthState). Inside a Stage:
	  * a world click is also a light strike (it still gives Power, through
	    Clicking); a short right-click, the gamepad's left trigger or the
	    Heavy button is a heavy strike (StrikeInput, CombatHud);
	  * a strike is sent only when this client's timer allows it, with the
	    same rule as the server (Shared.rules.Combat). Too early: nothing
	    happens and nothing is queued;
	  * the ring shows at once; damage shows when the server confirms it;
	  * the auto-clicker's strikes come from the server (auto = true), and
	    restart the light timer here too;
	  * the boss (BossSpawned, or in the horde when it comes alone) is drawn
	    big, its health on the HUD's boss bar, and its slams shown as a
	    circle on the floor; the Stage panel's pips count the horde only;
	  * at zero health the "You Died!" screen opens and strikes stop; the
	    choice goes to the server (DeathChoice), which answers with the new
	    health (or the spawn).
	Outside a Stage nothing of this exists.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Combat = require(ReplicatedStorage.Shared.rules.Combat)
local Net = require(script.Parent.Parent.platform.Net)
local StrikeInput = require(script.Parent.Parent.input.StrikeInput)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PlayerStats = require(script.Parent.Parent.state.PlayerStats)
local ShownState = require(script.Parent.Parent.state.ShownState)
local CombatHud = require(script.Parent.Parent.ui.CombatHud)
local DeathScreen = require(script.Parent.Parent.ui.DeathScreen)
local CombatVisuals = require(script.Parent.Parent.world.CombatVisuals)

type Kind = Combat.Kind

local Fighting = {}

local combat = Combat.default
local stage: number? = nil
local total = 0
local alive = 0
local dead = false
local timer = combat.newTimer()
local bossId: number? = nil
local bossMax: BigNum.BigNum? = nil

local function isBigNum(value: unknown): boolean
	return type(value) == "table" and type((value :: any).m) == "number" and type((value :: any).e) == "number"
end

-- The light strike's wait with the Attack Speed Upgrade (as the server uses).
local function lightCooldown(): number?
	local shown = ShownState.current()
	local data = shown and shown.data
	return if data then Stats.lightCooldownOf(data) else nil
end

local function strike(kind: Kind)
	if stage == nil or dead or not PlayerStats.ready() then
		return
	end
	local now = os.clock()
	if not combat.canStrike(timer, kind, now, lightCooldown()) then
		return
	end
	timer = combat.afterStrike(timer, kind, now)
	Net.send("Strike", kind)
	CombatVisuals.ring(kind)
end

local function onStageState(state: any)
	if type(state) ~= "table" then
		return
	end
	stage = if type(state.stage) == "number" then state.stage else nil
	local enemies = {}
	if stage and type(state.enemies) == "table" then
		for _, enemy in state.enemies do
			if
				type(enemy) == "table"
				and type(enemy.id) == "number"
				and typeof(enemy.position) == "Vector3"
				and isBigNum(enemy.health)
				and isBigNum(enemy.maxHealth)
			then
				table.insert(enemies, enemy)
			end
		end
	end
	-- The boss has its own bar; the pips count the horde only.
	bossId, bossMax = nil, nil
	local horde = 0
	for _, enemy in enemies do
		if enemy.kind == "boss" then
			bossId, bossMax = enemy.id, enemy.maxHealth
			CombatHud.setBoss(enemy.health, enemy.maxHealth)
		else
			horde += 1
		end
	end
	if bossId == nil then
		CombatHud.setBoss(nil, nil)
	end
	-- A horde cleared by a choice keeps its size: the pips turn grey.
	if stage == nil or horde > 0 or total == 0 then
		total = horde
	end
	alive = horde
	CombatVisuals.show(enemies)
	CombatHud.setStage(stage, state.cleared == true)
	CombatHud.setEnemies(alive, total)
	if stage == nil then
		dead = false
		DeathScreen.hide()
	end
end

local function onEnemiesHit(payload: any)
	if type(payload) ~= "table" or type(payload.hits) ~= "table" or not isBigNum(payload.damage) then
		return
	end
	local kind: Kind = if payload.kind == "heavy" then "heavy" else "light"
	if payload.auto == true then
		timer = combat.afterStrike(timer, "light", os.clock())
		CombatVisuals.ring("light")
	end
	for _, entry in payload.hits do
		if type(entry) == "table" and type(entry.id) == "number" and isBigNum(entry.health) then
			CombatVisuals.hit(entry.id, entry.health, payload.damage, kind)
			if entry.id == bossId then
				CombatHud.setBoss(entry.health, bossMax)
			elseif BigNum.isZero(entry.health) then
				alive = math.max(0, alive - 1)
			end
		end
	end
	CombatHud.setEnemies(alive, total)
end

local function onEnemiesMoved(list: any)
	if type(list) ~= "table" then
		return
	end
	local moves = {}
	for _, entry in list do
		if type(entry) == "table" and type(entry.id) == "number" and typeof(entry.position) == "Vector3" then
			table.insert(moves, entry)
		end
	end
	CombatVisuals.move(moves)
end

local function onEnemyAction(payload: any)
	if type(payload) ~= "table" or type(payload.id) ~= "number" or type(payload.duration) ~= "number" then
		return
	end
	if payload.action == "windup" then
		CombatVisuals.windup(payload.id, payload.duration)
	elseif payload.action == "slam" and typeof(payload.center) == "Vector3" and type(payload.radius) == "number" then
		CombatVisuals.slam(payload.id, payload.center, payload.radius, payload.duration)
	end
end

local function onBossSpawned(payload: any)
	local enemy = if type(payload) == "table" then payload.enemy else nil
	if
		type(enemy) ~= "table"
		or type(enemy.id) ~= "number"
		or typeof(enemy.position) ~= "Vector3"
		or not isBigNum(enemy.health)
		or not isBigNum(enemy.maxHealth)
	then
		return
	end
	bossId, bossMax = enemy.id, enemy.maxHealth
	CombatVisuals.add(enemy)
	CombatHud.setBoss(enemy.health, enemy.maxHealth)
end

local function onProjectileFired(payload: any)
	if
		type(payload) == "table"
		and type(payload.id) == "number"
		and typeof(payload.from) == "Vector3"
		and typeof(payload.velocity) == "Vector3"
		and type(payload.lifetime) == "number"
	then
		CombatVisuals.projectile(payload.id, payload.from, payload.velocity, payload.lifetime)
	end
end

local function onPlayerHit(payload: any)
	if type(payload) ~= "table" or not isBigNum(payload.damage) then
		return
	end
	if type(payload.projectile) == "number" then
		CombatVisuals.removeProjectile(payload.projectile)
	end
	CombatVisuals.playerHit(payload.damage)
	CombatHud.hurt()
end

local function onHealthState(payload: any)
	if type(payload) ~= "table" or not isBigNum(payload.health) or not isBigNum(payload.max) then
		return
	end
	CombatHud.setHealth(payload.health, payload.max, payload.regenerating == true)
	local nowDead = payload.dead == true
	if nowDead and not dead and stage then
		DeathScreen.show(stage, alive)
	elseif not nowDead and dead then
		DeathScreen.hide()
	end
	dead = nowDead
end

local function updateCooldowns()
	if stage == nil then
		return
	end
	local now = os.clock()
	for _, kind in { "light", "heavy" } :: { Kind } do
		local last = if kind == "light" then timer.light else timer.heavy
		local length = combat.cooldownOf(kind, lightCooldown())
		local left = if last then math.max(0, last + length - now) else 0
		CombatHud.setCooldown(kind, left, length)
	end
end

function Fighting.init()
	Net.on("StageState", onStageState)
	Net.on("EnemiesHit", onEnemiesHit)
	Net.on("EnemiesMoved", onEnemiesMoved)
	Net.on("EnemyAction", onEnemyAction)
	Net.on("BossSpawned", onBossSpawned)
	Net.on("ProjectileFired", onProjectileFired)
	Net.on("PlayerHit", onPlayerHit)
	Net.on("HealthState", onHealthState)
end

function Fighting.start()
	StrikeInput.connect(function()
		strike("light")
	end, function()
		strike("heavy")
	end)
	CombatHud.button("light").Activated:Connect(function()
		strike("light")
	end)
	CombatHud.button("heavy").Activated:Connect(function()
		strike("heavy")
	end)
	DeathScreen.onChoice(function(choice: string)
		Net.send("DeathChoice", choice)
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		CombatVisuals.update(dt)
		updateCooldowns()
	end)
end

return table.freeze(Fighting)
