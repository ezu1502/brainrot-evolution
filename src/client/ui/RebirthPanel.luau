--!strict
--[[
	The Rebirth panel (approved design, canvas boards 5 and 6): a window with
	the description, "before > after" cards for the multiplier and the Rebirth
	count, the bar to the required Level, the Rebirth button (grey "Reach Level
	N" until the server would accept it, then magenta "REBIRTH!" with a gold
	halo; that click is the confirmation) and Skip / Auto Rebirth (no action
	until monetization).

	Looks only: it shows the View it is given (state/RebirthView) and reports
	the confirmation; it never decides anything. Sizes are in LOOK below,
	colours in Theme, texts in Labels.rebirthPanel.

	  RebirthPanel.show(view, waiting)   waiting: a request is on its way
	  RebirthPanel.onConfirm(handler)
	  RebirthPanel.open() / close() / isOpen()
	  RebirthPanel.button(id)            "skipRebirth", "autoRebirth"
	  RebirthPanel.setAuto(owned, on)    Auto Rebirth's chip: the price, or
	                                     ON / OFF once owned (Phase 9)
	  RebirthPanel.autoText() -> string  (tests)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local RebirthView = require(script.Parent.Parent.state.RebirthView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local Store = require(script.Parent.Parent.platform.Store)
local PanelHost = require(script.Parent.PanelHost)

local TEXT = Labels.rebirthPanel
local LOOK = table.freeze({
	width = 600, -- the window; its body has 28 px of padding on each side
	content = 544,
	gap = 16, -- between the two cards and between the two lower buttons
	descriptionSize = 19,
	barHeight = 28,
	confirmHeight = 72,
	confirmText = 34,
	confirmBorder = 6, -- the button's ink outline, drawn outside it
	halo = 5, -- gold ring outside that outline when ready
	sideHeight = 58,
	sideText = 19,
})

local RebirthPanel = {}

local panel: Frame? = nil
local multiplierBefore: TextLabel
local multiplierAfter: TextLabel
local rebirthsBefore: TextLabel
local rebirthsAfter: TextLabel
local levelText: TextLabel
local percentText: TextLabel
local fill: Frame
local halo: Frame
local confirm: TextButton
local confirmLabel: TextLabel
local buttons: { [string]: GuiButton } = {}
local chips: { [string]: TextLabel } = {}
local handlers: { () -> () } = {}
local confirmEnabled = false

local function short(value: BigNum.BigNum): string
	return NumberFormat.short(value)
end

-- Builds the window (not shown). Exposed for tests.
function RebirthPanel.build(): Frame
	table.clear(buttons)
	local window, body, close = Widgets.panel({
		name = "RebirthPanel",
		title = TEXT.title,
		color = Theme.colors.magenta,
		width = LOOK.width,
	})
	window.Visible = false
	close.Activated:Connect(function()
		PanelHost.close()
	end)

	local description = Widgets.text({
		name = "Description",
		text = TEXT.description,
		size = LOOK.descriptionSize,
		color = Theme.colors.ink,
		bold = true,
	})
	description.LayoutOrder = 1
	description.Parent = body

	local cardWidth = (LOOK.content - LOOK.gap) / 2
	local cards = Widgets.group("Compare")
	cards.LayoutOrder = 2
	Widgets.list(cards, Enum.FillDirection.Horizontal, LOOK.gap)
	cards.Parent = body
	local multiplierCard
	multiplierCard, multiplierBefore, multiplierAfter = Widgets.compareCard("Multiplier", TEXT.multiplier, cardWidth)
	multiplierCard.LayoutOrder = 1
	multiplierCard.Parent = cards
	local rebirthsCard
	rebirthsCard, rebirthsBefore, rebirthsAfter = Widgets.compareCard("Rebirths", TEXT.rebirths, cardWidth)
	rebirthsCard.LayoutOrder = 2
	rebirthsCard.Parent = cards

	local progress = Widgets.group("Progress")
	progress.LayoutOrder = 3
	Widgets.list(progress, Enum.FillDirection.Vertical, 6)
	progress.Parent = body
	local labels = Instance.new("Frame")
	labels.Name = "Labels"
	labels.LayoutOrder = 1
	labels.BackgroundTransparency = 1
	labels.Size = UDim2.fromOffset(LOOK.content, 22)
	labels.Parent = progress
	levelText = Widgets.text({ name = "Level", text = "", size = 18, color = Theme.colors.ink })
	levelText.AnchorPoint = Vector2.new(0, 0.5)
	levelText.Position = UDim2.fromScale(0, 0.5)
	levelText.Parent = labels
	percentText = Widgets.text({ name = "Percent", text = "", size = 18, color = Theme.colors.ink })
	percentText.AnchorPoint = Vector2.new(1, 0.5)
	percentText.Position = UDim2.fromScale(1, 0.5)
	percentText.Parent = labels
	local bar
	bar, fill = Widgets.progressBar("Bar", Vector2.new(LOOK.content, LOOK.barHeight), Theme.colors.magenta)
	bar.LayoutOrder = 2
	bar.Parent = progress

	halo = Instance.new("Frame")
	halo.Name = "ConfirmHalo"
	halo.LayoutOrder = 4
	-- The ring shows only beyond the outline, so the frame is outline + ring
	-- larger than the button on every side.
	local ring = LOOK.confirmBorder + LOOK.halo
	halo.Size = UDim2.fromOffset(LOOK.content, LOOK.confirmHeight + 2 * ring)
	halo.BackgroundColor3 = Theme.colors.gold
	Widgets.corner(halo, UDim.new(0, 20 + ring))
	halo.Parent = body
	local _chip
	confirm, _chip, confirmLabel = Widgets.button({
		name = "Confirm",
		size = Vector2.new(LOOK.content - 2 * ring, LOOK.confirmHeight),
		color = Theme.colors.magenta,
		text = TEXT.confirm,
		textSize = LOOK.confirmText,
		radius = 20,
		border = LOOK.confirmBorder,
	})
	confirm.AnchorPoint = Vector2.new(0.5, 0.5)
	confirm.Position = UDim2.fromScale(0.5, 0.5)
	confirm.Parent = halo
	confirm.Activated:Connect(function()
		if confirmEnabled then
			for _, handler in handlers do
				handler()
			end
		end
	end)

	local side = Widgets.group("Side")
	side.LayoutOrder = 5
	Widgets.list(side, Enum.FillDirection.Horizontal, LOOK.gap)
	side.Parent = body
	for index, entry in { { id = "skipRebirth", text = TEXT.skip, color = Theme.colors.cyan }, { id = "autoRebirth", text = TEXT.auto, color = Theme.colors.gold } } do
		local button, chipLabel = Widgets.button({
			name = entry.id,
			size = Vector2.new(cardWidth, LOOK.sideHeight),
			color = entry.color,
			text = entry.text,
			textSize = LOOK.sideText,
			radius = 16,
			border = 5,
			-- The Robux price of each (Phase 9; the key is its product).
			chip = { text = Store.priceText(entry.id), color = Theme.colors.paleGold },
		})
		button.LayoutOrder = index
		button.Parent = side
		buttons[entry.id] = button
		chips[entry.id] = chipLabel :: TextLabel
	end

	panel = window
	return window
end

-- Shows a view. waiting: a Rebirth request is on its way (the button waits).
function RebirthPanel.show(view: RebirthView.View, waiting: boolean)
	multiplierBefore.Text = "x" .. short(view.multiplier)
	multiplierAfter.Text = "x" .. short(view.nextMultiplier)
	rebirthsBefore.Text = short(BigNum.fromNumber(view.rebirths))
	rebirthsAfter.Text = short(BigNum.fromNumber(view.nextRebirths))
	levelText.Text = `{Labels.level} {view.level} / {view.requiredLevel}`
	percentText.Text = RebirthView.percentText(view.progress)
	fill.Size = UDim2.fromScale(view.progress, 1)

	confirmEnabled = view.ready and not waiting
	local stroke = confirmLabel:FindFirstChildOfClass("UIStroke")
	if confirmEnabled then
		confirm.BackgroundColor3 = Theme.colors.magenta
		confirmLabel.Text = TEXT.confirm
		confirmLabel.TextColor3 = Theme.colors.white
		halo.BackgroundTransparency = 0
	else
		confirm.BackgroundColor3 = Theme.colors.disabled
		confirmLabel.Text = if waiting then TEXT.waiting else string.format(TEXT.reachLevel, view.requiredLevel)
		confirmLabel.TextColor3 = Theme.colors.disabledText
		halo.BackgroundTransparency = 1
	end
	if stroke then
		stroke.Enabled = confirmEnabled
	end
end

function RebirthPanel.onConfirm(handler: () -> ())
	table.insert(handlers, handler)
end

function RebirthPanel.open()
	local window = panel
	assert(window, "RebirthPanel.open before it was built")
	PanelHost.open(window)
end

function RebirthPanel.close()
	local window = panel
	if window and PanelHost.isOpen(window) then
		PanelHost.close()
	end
end

function RebirthPanel.isOpen(): boolean
	local window = panel
	return window ~= nil and PanelHost.isOpen(window)
end

function RebirthPanel.button(id: string): GuiButton?
	return buttons[id]
end

function RebirthPanel.setAuto(owned: boolean, on: boolean)
	local chip = chips.autoRebirth
	local button = buttons.autoRebirth
	if not (chip and button) then
		return
	end
	chip.Text = if not owned then Store.priceText("autoRebirth") elseif on then TEXT.autoOn else TEXT.autoOff
	button.BackgroundColor3 = if owned and on then Theme.colors.green else Theme.colors.gold
end

function RebirthPanel.autoText(): string
	local chip = chips.autoRebirth
	return if chip then chip.Text else ""
end

function RebirthPanel.init()
	RebirthPanel.build()
end

return RebirthPanel
