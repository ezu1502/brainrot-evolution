--!strict
--[[
	How a fight looks to the local player. Only looks: the server decides
	every hit. Everything here is created on this client alone, so nobody
	else sees this player's enemies.

	  * enemies: PROVISIONAL shapes until the Brainrots come (a red cube
	    with eyes for close combat, a purple ball for shooters), with a red
	    health bar above. They glide to where the server says they are and
	    face the player;
	  * a melee wind-up: the enemy swells and turns yellow, so the player
	    can step away;
	  * shots: purple orbs flying straight (the server decides the hit);
	  * the player hit: a red number over the character;
	  * the boss: a much bigger provisional shape (its health is on the HUD's
	    boss bar, not over it); before a slam, a red circle on the floor shows
	    where it lands;
	  * a hit: the enemy flashes, its bar drops and the damage floats up
	    (white for a light strike, orange and bigger for a heavy one);
	  * a defeated enemy shrinks away;
	  * the strike itself: a ring on the floor around the character, as wide
	    as the strike's reach (white light, orange heavy).

	  CombatVisuals.show(enemies)         replaces the horde on screen
	  CombatVisuals.clear()
	  CombatVisuals.hit(id, health, damage, kind)
	  CombatVisuals.ring(kind)
	  CombatVisuals.move({ { id, position } })
	  CombatVisuals.windup(id, duration)
	  CombatVisuals.add(enemy)            one more enemy (the boss)
	  CombatVisuals.slam(id, center, radius, duration)
	  CombatVisuals.projectile(id, from, velocity, lifetime)
	  CombatVisuals.removeProjectile(id)
	  CombatVisuals.playerHit(damage)
	  CombatVisuals.update(dt)            every frame (motion and shots)

	Looks in Theme.combat.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Combat = require(ReplicatedStorage.Shared.rules.Combat)
local Theme = require(script.Parent.Parent.ui.Theme)

type BigNum = BigNum.BigNum
type Kind = "light" | "heavy"

export type EnemyInfo = {
	id: number,
	kind: string,
	position: Vector3,
	health: BigNum,
	maxHealth: BigNum,
}

type Shown = {
	model: Model,
	body: BasePart,
	fill: Frame,
	maxHealth: BigNum,
	color: Color3,
	size: Vector3,
	center: Vector3, -- where it is drawn now
	target: Vector3, -- where the server says it is
}
type Shot = { part: BasePart, from: Vector3, velocity: Vector3, age: number, lifetime: number }

local LOOK = Theme.combat

local CombatVisuals = {}

local folder: Folder? = nil
local shown: { [number]: Shown } = {}
local shots: { [number]: Shot } = {}

local function container(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "LocalFight"
	created.Parent = workspace
	folder = created
	return created
end

local function part(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local result = Instance.new("Part")
	result.Name = name
	result.Size = size
	result.Color = color
	result.Material = Enum.Material.SmoothPlastic
	result.Anchored = true
	result.CanCollide = false
	result.CanQuery = false
	result.CanTouch = false
	result.Parent = parent
	return result
end

local function healthBar(body: BasePart): Frame
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromScale(LOOK.barSize.X, LOOK.barSize.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, LOOK.enemySize / 2 + 1.2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = LOOK.barMaxDistance
	gui.Adornee = body
	gui.Parent = body

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.fromScale(1, 1)
	track.BackgroundColor3 = Theme.colors.ink
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = track
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 3)
	padding.PaddingRight = UDim.new(0, 3)
	padding.PaddingTop = UDim.new(0, 3)
	padding.PaddingBottom = UDim.new(0, 3)
	padding.Parent = track
	track.Parent = gui

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = LOOK.barFill
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill
	fill.Parent = track
	return fill
end

local function fractionOf(health: BigNum, maxHealth: BigNum): number
	if BigNum.isZero(maxHealth) then
		return 0
	end
	return math.clamp(BigNum.toNumber(BigNum.div(health, maxHealth)), 0, 1)
end

-- Where the enemy looks at first: the local character, or the room's entrance.
local function facing(position: Vector3): Vector3
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return Vector3.new(root.Position.X, position.Y, root.Position.Z)
	end
	return position + Vector3.new(0, 0, 1)
end

-- Where an enemy is drawn: the server's position is the spawn height above
-- the floor, the shape stands on the floor.
local function drawnAt(position: Vector3, size: number?): Vector3
	return position - Vector3.new(0, LOOK.spawnHeight - (size or LOOK.enemySize) / 2, 0)
end

local function build(enemy: EnemyInfo): Shown
	local boss = enemy.kind == "boss"
	local size = if boss then LOOK.enemySize * LOOK.bossScale else LOOK.enemySize
	local shooter = enemy.kind == "shooter"
	local color = if boss then LOOK.bossColor elseif shooter then LOOK.shooterColor else LOOK.meleeColor
	local model = Instance.new("Model")
	model.Name = `Enemy{enemy.id}`
	local center = drawnAt(enemy.position, size)
	local look = CFrame.lookAt(center, facing(center))
	local body = part("Body", Vector3.new(size, size, size), color, model)
	if shooter then
		body.Shape = Enum.PartType.Ball
	end
	body.CFrame = look
	for _, side in { -1, 1 } do
		local eye = part("Eye", Vector3.new(size * 0.18, size * 0.24, 0.15), LOOK.eyeColor, model)
		eye.CFrame = look * CFrame.new(side * size * 0.2, size * 0.18, -size / 2 - 0.05)
	end
	model.PrimaryPart = body
	local fill = healthBar(body)
	fill.Size = UDim2.fromScale(fractionOf(enemy.health, enemy.maxHealth), 1)
	if boss then
		-- Its health is the HUD's boss bar.
		(body:FindFirstChild("HealthBar") :: BillboardGui).Enabled = false
	end
	model.Parent = container()
	return {
		model = model,
		body = body,
		fill = fill,
		maxHealth = enemy.maxHealth,
		color = color,
		size = body.Size,
		center = center,
		target = center,
	}
end

function CombatVisuals.clear()
	for _, entry in shown do
		entry.model:Destroy()
	end
	table.clear(shown)
	for _, shot in shots do
		shot.part:Destroy()
	end
	table.clear(shots)
end

function CombatVisuals.move(list: { { id: number, position: Vector3 } })
	for _, entry in list do
		local enemy = shown[entry.id]
		if enemy then
			enemy.target = drawnAt(entry.position, enemy.size.Y)
		end
	end
end

function CombatVisuals.windup(id: number, duration: number)
	local enemy = shown[id]
	if not enemy then
		return
	end
	local grow = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(enemy.body, grow, { Color = LOOK.windupColor, Size = enemy.size * LOOK.windupGrow }):Play()
	task.delay(duration, function()
		if enemy.body.Parent then
			TweenService:Create(enemy.body, TweenInfo.new(0.15), { Color = enemy.color, Size = enemy.size }):Play()
		end
	end)
end

function CombatVisuals.projectile(id: number, from: Vector3, velocity: Vector3, lifetime: number)
	local size = LOOK.projectileSize
	local orb = part("Shot", Vector3.new(size, size, size), LOOK.projectileColor, container())
	orb.Shape = Enum.PartType.Ball
	orb.Material = Enum.Material.Neon
	orb.CastShadow = false
	orb.Position = from
	shots[id] = { part = orb, from = from, velocity = velocity, age = 0, lifetime = lifetime }
end

function CombatVisuals.removeProjectile(id: number)
	local shot = shots[id]
	if shot then
		shot.part:Destroy()
		shots[id] = nil
	end
end

function CombatVisuals.update(dt: number)
	local alpha = 1 - math.exp(-LOOK.followSpeed * dt)
	for _, enemy in shown do
		local center = enemy.center:Lerp(enemy.target, alpha)
		enemy.center = center
		enemy.model:PivotTo(CFrame.lookAt(center, facing(center)))
	end
	for id, shot in shots do
		shot.age += dt
		if shot.age >= shot.lifetime then
			CombatVisuals.removeProjectile(id)
		else
			shot.part.Position = shot.from + shot.velocity * shot.age
		end
	end
end

function CombatVisuals.show(enemies: { EnemyInfo })
	CombatVisuals.clear()
	for _, enemy in enemies do
		shown[enemy.id] = build(enemy)
	end
end

function CombatVisuals.add(enemy: EnemyInfo)
	if not shown[enemy.id] then
		shown[enemy.id] = build(enemy)
	end
end

-- The boss is about to slam: the circle where it lands, for `duration`.
function CombatVisuals.slam(id: number, center: Vector3, radius: number, duration: number)
	CombatVisuals.windup(id, duration)
	local floor = center - Vector3.new(0, LOOK.spawnHeight - 0.08, 0)
	local circle = part("SlamArea", Vector3.new(0.15, radius * 2, radius * 2), LOOK.slamColor, container())
	circle.Shape = Enum.PartType.Cylinder
	circle.Material = Enum.Material.Neon
	circle.CastShadow = false
	circle.Transparency = LOOK.slamTransparency
	circle.CFrame = CFrame.new(floor) * CFrame.Angles(0, 0, math.rad(90))
	-- It pulses a little while it waits, then flashes as the slam lands.
	local pulse = TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(circle, pulse, { Transparency = math.min(1, LOOK.slamTransparency + 0.2) }):Play()
	task.delay(duration, function()
		if circle.Parent then
			circle.Transparency = 0.2
			TweenService:Create(circle, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			Debris:AddItem(circle, 0.3)
		end
	end)
end

local function damageNumber(at: Vector3, damage: BigNum, kind: Kind, color: Color3?)
	local heavy = kind == "heavy"
	local scale = if heavy then LOOK.damageHeavyScale else 1
	local anchor = part("DamageAnchor", Vector3.new(0.2, 0.2, 0.2), Color3.new(), container())
	anchor.Transparency = 1
	anchor.Position = at
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(LOOK.damageSize.X * scale, LOOK.damageSize.Y * scale)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.font
	label.TextScaled = true
	label.Text = string.format(Labels.combat.damage, NumberFormat.short(damage))
	label.TextColor3 = color or if heavy then LOOK.damageHeavy else LOOK.damageLight
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = gui
	local info = TweenInfo.new(LOOK.damageDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, LOOK.damageRise, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	Debris:AddItem(anchor, LOOK.damageDuration + 0.1)
end

-- The damage the player took, floating over their head.
function CombatVisuals.playerHit(damage: BigNum)
	local character = (Players.LocalPlayer :: Player).Character
	local head = character and character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		damageNumber(head.Position + Vector3.new(1.5, 1.5, 0), damage, "light", LOOK.hurtNumber)
	end
end

function CombatVisuals.hit(id: number, health: BigNum, damage: BigNum, kind: Kind)
	local entry = shown[id]
	if not entry then
		return
	end
	damageNumber(entry.body.Position + Vector3.new(0, LOOK.enemySize / 2 + 2, 0), damage, kind)
	if BigNum.isZero(health) then
		shown[id] = nil
		local info = TweenInfo.new(LOOK.defeatDuration, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, child in entry.model:GetChildren() do
			if child:IsA("BasePart") then
				TweenService:Create(child, info, { Size = child.Size * 0.1, Transparency = 1 }):Play()
			end
		end
		local bar = entry.body:FindFirstChild("HealthBar")
		if bar then
			bar:Destroy()
		end
		Debris:AddItem(entry.model, LOOK.defeatDuration + 0.05)
		return
	end
	entry.fill.Size = UDim2.fromScale(fractionOf(health, entry.maxHealth), 1)
	entry.body.Color = LOOK.hitFlash
	TweenService:Create(entry.body, TweenInfo.new(LOOK.hitFlashDuration), { Color = entry.color }):Play()
end

function CombatVisuals.ring(kind: Kind)
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return
	end
	local feet = root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 - 0.1, 0)
	local diameter = Combat.default.radius * 2
	local ring = part("StrikeRing", Vector3.new(0.2, 2, 2), if kind == "heavy" then LOOK.heavyRing else LOOK.lightRing, container())
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Transparency = LOOK.ringTransparency
	ring.CastShadow = false
	-- A cylinder's axis is X: lay it flat.
	ring.CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.rad(90))
	local info = TweenInfo.new(LOOK.ringDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(0.2, diameter, diameter), Transparency = 1 }):Play()
	Debris:AddItem(ring, LOOK.ringDuration + 0.05)
end

return CombatVisuals
