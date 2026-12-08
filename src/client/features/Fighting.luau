--!strict
--[[
	Fighting on the client: input -> own timer -> send -> show.

	The server says which Stage the player is in and what their horde is
	(StageState), and what each strike hit (EnemiesHit). Inside a Stage:
	  * a world click is also a light strike (it still gives Power, through
	    Clicking); a short right-click, the gamepad's left trigger or the
	    Heavy button is a heavy strike (StrikeInput, CombatHud);
	  * a strike is sent only when this client's timer allows it, with the
	    same rule as the server (Shared.rules.Combat). Too early: nothing
	    happens and nothing is queued;
	  * the ring shows at once; damage shows when the server confirms it;
	  * the auto-clicker's strikes come from the server (auto = true), and
	    restart the light timer here too.
	Outside a Stage nothing of this exists.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Combat = require(ReplicatedStorage.Shared.rules.Combat)
local Net = require(script.Parent.Parent.platform.Net)
local StrikeInput = require(script.Parent.Parent.input.StrikeInput)
local PlayerStats = require(script.Parent.Parent.state.PlayerStats)
local CombatHud = require(script.Parent.Parent.ui.CombatHud)
local CombatVisuals = require(script.Parent.Parent.world.CombatVisuals)

type Kind = Combat.Kind

local Fighting = {}

local combat = Combat.default
local stage: number? = nil
local total = 0
local alive = 0
local timer = combat.newTimer()

local function isBigNum(value: unknown): boolean
	return type(value) == "table" and type((value :: any).m) == "number" and type((value :: any).e) == "number"
end

local function strike(kind: Kind)
	if stage == nil or not PlayerStats.ready() then
		return
	end
	local now = os.clock()
	if not combat.canStrike(timer, kind, now) then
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
	total, alive = #enemies, #enemies
	CombatVisuals.show(enemies)
	CombatHud.setStage(stage)
	CombatHud.setEnemies(alive, total)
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
			if BigNum.isZero(entry.health) then
				alive = math.max(0, alive - 1)
			end
		end
	end
	CombatHud.setEnemies(alive, total)
end

local function updateCooldowns()
	if stage == nil then
		return
	end
	local now = os.clock()
	for _, kind in { "light", "heavy" } :: { Kind } do
		local last = if kind == "light" then timer.light else timer.heavy
		local length = combat.cooldownOf(kind)
		local left = if last then math.max(0, last + length - now) else 0
		CombatHud.setCooldown(kind, left, length)
	end
end

function Fighting.init()
	Net.on("StageState", onStageState)
	Net.on("EnemiesHit", onEnemiesHit)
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
	RunService.RenderStepped:Connect(updateCooldowns)
end

return table.freeze(Fighting)
