--!strict
--[[
	The HUD pieces of a fight, shown only inside a Stage (canvas board 9):
	  * the Stage panel under STAGES: "STAGE 3" and one pip per enemy of the
	    horde (grey once defeated);
	  * the strike buttons over the auto-click buttons: Light and Heavy, each
	    darkened from the top while it waits, with the seconds left. They are
	    real buttons: on a touch screen they are how a player strikes;
	  * the player's health bar over the Power ("HP 430 / 574", green, red
	    when low), glowing with "+15%/s" while it recovers;
	  * a red flash over the screen when the player is hit;
	  * the boss bar under the Stage panel: "BOSS 4.5M / 7.6M" (board 14).

	  CombatHud.setStage(stage?, cleared?)  nil hides everything
	  CombatHud.markCleared(stage)
	  CombatHud.setEnemies(alive, total)
	  CombatHud.setCooldown(kind, left, total)   left 0: ready
	  CombatHud.setHealth(health, max, regenerating)
	  CombatHud.hurt()                      the red flash
	  CombatHud.setBoss(health?, max?)      nil hides the boss bar
	  CombatHud.button(kind) -> GuiButton
	  CombatHud.build()                     (exposed for tests; init builds it)

	Looks in Theme.combat, places in HudLayout.combat, texts in Labels.combat.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local HudLayout = require(script.Parent.HudLayout)
local Hud = require(script.Parent.Hud)

type Kind = "light" | "heavy"
type Strike = { button: TextButton, shade: Frame, seconds: TextLabel }

local LOOK = Theme.combat
local TEXT = Labels.combat

local CombatHud = {}

local panel: Frame? = nil
local shownStage: number? = nil
local panelTitle: TextLabel? = nil
local pips: Frame? = nil
local strikesRegion: Frame? = nil
local strikes: { [Kind]: Strike } = {}
type HealthBar = { bar: Frame, fill: Frame, value: TextLabel, regen: TextLabel, glow: UIStroke }
local healthBar: HealthBar? = nil
type BossBar = { region: Frame, fill: Frame, value: TextLabel }
local bossBar: BossBar? = nil
local flash: Frame? = nil

local function buildPanel()
	local layout = HudLayout.combat.stagePanel
	local top = HudLayout.top + HudLayout.teleport.size.Y + layout.gap
	local region = Hud.region("StagePanel", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, top))
	region.Visible = false

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.fromOffset(layout.size.X, layout.size.Y)
	frame.BackgroundColor3 = Theme.colors.ink
	frame.BackgroundTransparency = Theme.panelTransparency
	Widgets.corner(frame, UDim.new(0.5, 0))
	Widgets.border(frame, 4)
	Widgets.list(frame, Enum.FillDirection.Horizontal, 14)
	frame.Parent = region

	local title = Widgets.text({ name = "Title", text = "", size = 22, stroke = Theme.stroke.small })
	title.LayoutOrder = 1
	title.Parent = frame

	local row = Widgets.group("Pips")
	row.LayoutOrder = 2
	Widgets.list(row, Enum.FillDirection.Horizontal, 5)
	row.Parent = frame

	panel, panelTitle, pips = region, title, row
end

local function strikeButton(kind: Kind, size: number, color: Color3, emoji: string, caption: string): Frame
	local column = Widgets.group(kind)
	Widgets.list(column, Enum.FillDirection.Vertical, 4)

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = 1
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = color
	button.ClipsDescendants = true
	Widgets.corner(button, UDim.new(0.5, 0))
	Widgets.border(button, 5)
	local icon = Widgets.icon({ emoji = emoji }, math.floor(size * 0.55))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Parent = button
	Widgets.pressable(button)

	-- The wait: a dark sweep that shrinks towards the bottom as time passes.
	local shade = Instance.new("Frame")
	shade.Name = "Cooldown"
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Theme.colors.ink
	shade.BackgroundTransparency = LOOK.cooldownShade
	shade.BorderSizePixel = 0
	shade.ZIndex = 2
	shade.Parent = button

	local seconds = Widgets.text({ name = "Seconds", text = "", size = 20, stroke = Theme.stroke.small })
	seconds.AnchorPoint = Vector2.new(0.5, 0.5)
	seconds.Position = UDim2.fromScale(0.5, 0.5)
	seconds.ZIndex = 3
	seconds.Parent = button
	button.Parent = column

	local chip = Widgets.text({ name = "Caption", text = caption, size = 12 })
	chip.LayoutOrder = 2
	chip.BackgroundColor3 = Theme.colors.ink
	chip.BackgroundTransparency = 0
	Widgets.corner(chip, UDim.new(0.5, 0))
	Widgets.padding(chip, 8, 8, 3, 3)
	chip.Parent = column

	strikes[kind] = { button = button, shade = shade, seconds = seconds }
	return column
end

local function buildStrikes()
	local layout = HudLayout.combat.strikes
	local side = HudLayout.side
	local x = HudLayout.center.width / 2 + side.offset + side.width / 2
	local sideHeight = #side.items * side.height + (#side.items - 1) * side.gap
	local bottom = HudLayout.bottom + sideHeight + layout.above
	local region = Hud.region("Strikes", Vector2.new(0.5, 1), UDim2.new(0.5, x, 1, -bottom))
	region.Visible = false
	local list = Widgets.list(region, Enum.FillDirection.Horizontal, layout.gap)
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom

	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local light = strikeButton("light", LOOK.lightButton, Theme.colors.cream, "👊", if touch then TEXT.lightTouch else TEXT.light)
	light.LayoutOrder = 1
	light.Parent = region
	local heavy = strikeButton("heavy", LOOK.heavyButton, Theme.colors.orange, "💥", if touch then TEXT.heavyTouch else TEXT.heavy)
	heavy.LayoutOrder = 2
	heavy.Parent = region
	strikesRegion = region
end

local function buildHealth()
	local bar, fill = Widgets.progressBar("Health", LOOK.healthBarSize, LOOK.healthFill)
	bar.Visible = false
	local glow = Instance.new("UIStroke")
	glow.Name = "Glow"
	glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glow.Color = LOOK.regenGlow
	glow.Thickness = 4
	glow.Transparency = 1
	glow.Parent = bar

	local overlay = Instance.new("Frame")
	overlay.Name = "Texts"
	overlay.BackgroundTransparency = 1
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 2
	Widgets.padding(overlay, 12, 12)
	local list = Widgets.list(overlay, Enum.FillDirection.Horizontal, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	overlay.Parent = bar

	local caption = Widgets.text({ name = "Caption", text = TEXT.health, size = 18, stroke = Theme.stroke.small })
	caption.LayoutOrder = 1
	caption.ZIndex = 2
	caption.Parent = overlay
	local regen = Widgets.text({ name = "Regen", text = "", size = 14, stroke = Theme.stroke.small })
	regen.LayoutOrder = 2
	regen.ZIndex = 2
	regen.Parent = overlay
	local value = Widgets.text({ name = "Value", text = "", size = 18, stroke = Theme.stroke.small })
	value.LayoutOrder = 3
	value.ZIndex = 2
	value.TextXAlignment = Enum.TextXAlignment.Right
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = value
	value.Parent = overlay

	Hud.mount("health", bar)
	healthBar = { bar = bar, fill = fill, value = value, regen = regen, glow = glow }
end

local function buildBossBar()
	local layout = HudLayout.combat
	local top = HudLayout.top + HudLayout.teleport.size.Y + layout.stagePanel.gap + layout.stagePanel.size.Y + layout.bossBar.gap
	local region = Hud.region("BossBar", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, top))
	region.Visible = false
	local bar, fill = Widgets.progressBar("Boss", LOOK.bossBarSize, LOOK.bossBarFill)
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Color = LOOK.bossBarOutline
	outline.Thickness = 3
	outline.Parent = bar
	local overlay = Instance.new("Frame")
	overlay.Name = "Texts"
	overlay.BackgroundTransparency = 1
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 2
	Widgets.padding(overlay, 14, 14)
	local list = Widgets.list(overlay, Enum.FillDirection.Horizontal, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	overlay.Parent = bar
	local caption = Widgets.text({ name = "Caption", text = Labels.journey.bossBar, size = 19, color = LOOK.bossBarOutline, stroke = Theme.stroke.small })
	caption.LayoutOrder = 1
	caption.ZIndex = 2
	caption.Parent = overlay
	local value = Widgets.text({ name = "Value", text = "", size = 19, stroke = Theme.stroke.small })
	value.LayoutOrder = 2
	value.ZIndex = 2
	value.TextXAlignment = Enum.TextXAlignment.Right
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = value
	value.Parent = overlay
	bar.Parent = region
	bossBar = { region = region, fill = fill, value = value }
end

function CombatHud.build()
	table.clear(strikes)
	buildPanel()
	buildStrikes()
	buildHealth()
	buildBossBar()
end

-- `cleared`: the Stage is cleared in this run ("STAGE 3 CLEAR").
function CombatHud.setStage(stage: number?, cleared: boolean?)
	local region, title, strikeRegion = panel, panelTitle, strikesRegion
	assert(region and title and strikeRegion, "CombatHud.setStage before build")
	shownStage = stage
	region.Visible = stage ~= nil
	strikeRegion.Visible = stage ~= nil
	if stage == nil and bossBar then
		bossBar.region.Visible = false
	end
	if healthBar then
		healthBar.bar.Visible = stage ~= nil
	end
	if stage then
		title.Text = string.format(if cleared then Labels.journey.panelCleared else TEXT.stage, stage)
	end
end

-- The Stage the panel shows was just cleared.
function CombatHud.markCleared(stage: number)
	if shownStage == stage then
		CombatHud.setStage(stage, true)
	end
end

function CombatHud.setEnemies(alive: number, total: number)
	local row = pips
	assert(row, "CombatHud.setEnemies before build")
	local existing: { Frame } = {}
	for _, child in row:GetChildren() do
		if child:IsA("Frame") then
			table.insert(existing, child)
		end
	end
	for index = #existing + 1, total do
		local pip = Instance.new("Frame")
		pip.Name = `Pip{index}`
		pip.LayoutOrder = index
		pip.Size = UDim2.fromOffset(LOOK.pipSize, LOOK.pipSize)
		Widgets.corner(pip, UDim.new(0.5, 0))
		Widgets.border(pip, 3)
		pip.Parent = row
		table.insert(existing, pip)
	end
	for index, pip in existing do
		pip.Visible = index <= total
		-- The defeated ones first, so the row empties from the left.
		pip.BackgroundColor3 = if index <= total - alive then LOOK.pipDefeated else LOOK.pipAlive
	end
end

function CombatHud.setCooldown(kind: Kind, left: number, total: number)
	local strike = strikes[kind]
	assert(strike, "CombatHud.setCooldown before build")
	local fraction = if total > 0 then math.clamp(left / total, 0, 1) else 0
	strike.shade.Size = UDim2.fromScale(1, fraction)
	strike.seconds.Text = if left > 0 then string.format(TEXT.seconds, left) else ""
end

function CombatHud.setHealth(health: BigNum.BigNum, max: BigNum.BigNum, regenerating: boolean)
	local entry = healthBar
	assert(entry, "CombatHud.setHealth before build")
	local fraction = 0
	if not BigNum.isZero(max) then
		fraction = math.clamp(BigNum.toNumber(BigNum.div(health, max)), 0, 1)
	end
	entry.fill.Size = UDim2.fromScale(fraction, 1)
	entry.fill.Visible = fraction > 0
	entry.fill.BackgroundColor3 = if fraction < LOOK.lowFraction then LOOK.healthLow else LOOK.healthFill
	entry.value.Text = string.format(TEXT.healthValue, NumberFormat.short(health), NumberFormat.short(max))
	entry.regen.Text = if regenerating then string.format(TEXT.regen, math.round(Balance.health.regenPerSecond * 100)) else ""
	entry.glow.Transparency = if regenerating then 0.2 else 1
end

function CombatHud.setBoss(health: BigNum.BigNum?, max: BigNum.BigNum?)
	local entry = bossBar
	assert(entry, "CombatHud.setBoss before build")
	if health == nil or max == nil or BigNum.isZero(health) then
		entry.region.Visible = false
		return
	end
	entry.region.Visible = true
	local fraction = if BigNum.isZero(max) then 0 else math.clamp(BigNum.toNumber(BigNum.div(health, max)), 0, 1)
	entry.fill.Size = UDim2.fromScale(fraction, 1)
	entry.value.Text = string.format(TEXT.healthValue, NumberFormat.short(health), NumberFormat.short(max))
end

function CombatHud.hurt()
	local frame = flash
	if not frame then
		return
	end
	frame.BackgroundTransparency = LOOK.hurtFlashTransparency
	TweenService:Create(frame, TweenInfo.new(LOOK.hurtFlashDuration), { BackgroundTransparency = 1 }):Play()
end

function CombatHud.button(kind: Kind): GuiButton
	local strike = strikes[kind]
	assert(strike, "CombatHud.button before build")
	return strike.button
end

function CombatHud.init()
	CombatHud.build()
	-- The hit flash covers the whole screen, under the HUD.
	local gui = Instance.new("ScreenGui")
	gui.Name = "HurtFlash"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = LOOK.hurtFlash
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	flash = frame
end

return CombatHud
