--!strict
--[[
	The QUESTS panel (Phase 8, canvas board 24). It only draws a QuestsView
	screen and reports presses; client/features/Questing asks the server.

	Tabs DAILY n/4, WEEKLY n/10 and HISTORY, the renewal countdown, and one
	row per quest: icon, what it asks, a bar with "have / goal", the reward
	and CLAIM (green when done), or CLAIMED faded.

	  QuestsPanel.render(screen) / open() / isOpen() / tab()
	  QuestsPanel.on(action, callback)   "claim"(id), "tab"(name)
	  QuestsPanel.press(action, ...)     (tests) runs a press
	  QuestsPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.quests, texts in Labels.quests.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local QuestsView = require(script.Parent.Parent.state.QuestsView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.quests
local TEXT = Labels.quests
local INK = Theme.colors.ink

local QuestsPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local parts: any = {}
local currentTab = "daily"
local lastKey: string? = nil

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function QuestsPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function QuestsPanel.press(action: string, ...: any)
	emit(action, ...)
end

function QuestsPanel.tab(): string
	return currentTab
end

local function short(value: number): string
	return NumberFormat.short(BigNum.fromNumber(value))
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

local function row(entry: QuestsView.Row, order: number, width: number): Frame
	local made = Instance.new("Frame")
	made.Name = entry.id
	made.LayoutOrder = order
	made.Size = UDim2.fromOffset(width, LOOK.rowHeight)
	made.BackgroundColor3 = Theme.colors.white
	made.BackgroundTransparency = if entry.state == "claimed" then 0.5 else 0
	Widgets.corner(made, UDim.new(0, 16))
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 4
	stroke.Color = if entry.state == "claim" then Theme.colors.green else INK
	stroke.Parent = made
	Widgets.padding(made, 14, 14)
	local layout = Widgets.list(made, Enum.FillDirection.Horizontal, 16)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	label("Icon", (LOOK.icons :: { [string]: string })[entry.icon] or LOOK.fallback, 28, INK, 1, made)

	local middle = Instance.new("Frame")
	middle.Name = "Middle"
	middle.LayoutOrder = 2
	middle.BackgroundTransparency = 1
	middle.Size = UDim2.fromOffset(0, 0)
	middle.AutomaticSize = Enum.AutomaticSize.Y
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = middle
	local middleLayout = Widgets.list(middle, Enum.FillDirection.Vertical, 6)
	middleLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Text", entry.text, 17, INK, 1, middle)
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.LayoutOrder = 2
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, 22)
	local lineLayout = Widgets.list(line, Enum.FillDirection.Horizontal, 10)
	lineLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local done = entry.state ~= "progress"
	local bar, fill = Widgets.progressBar("Bar", Vector2.new(100, 22), if done then LOOK.barDone else LOOK.bar)
	bar.LayoutOrder = 1
	local barGrow = Instance.new("UIFlexItem")
	barGrow.FlexMode = Enum.UIFlexMode.Fill
	barGrow.Parent = bar
	fill.Size = UDim2.fromScale(math.clamp(entry.have / entry.goal, 0, 1), 1)
	bar.Parent = line
	label("Count", string.format(TEXT.progress, short(entry.have), short(entry.goal)), 13, INK, 2, line)
	line.Parent = middle
	middle.Parent = made

	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.LayoutOrder = 3
	chip.BackgroundColor3 = INK
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 24)
	Widgets.corner(chip, UDim.new(0, 10))
	Widgets.padding(chip, 9, 9)
	Widgets.list(chip, Enum.FillDirection.Horizontal, 0)
	label("Reward", entry.reward, 12, Theme.colors.paleGold, 1, chip)
	chip.Parent = made

	if entry.state == "claimed" then
		local claimed = label("State", TEXT.claimed, 15, Theme.colors.green, 4, made)
		claimed.AutomaticSize = Enum.AutomaticSize.Y
		claimed.Size = UDim2.fromOffset(110, 0)
	else
		local claim = Widgets.button({
			name = "Claim",
			size = Vector2.new(110, 40),
			color = if entry.state == "claim" then Theme.colors.green else Theme.colors.disabled,
			text = TEXT.claim,
			textSize = 15,
			radius = 12,
			border = 4,
		})
		claim.LayoutOrder = 4
		claim.Activated:Connect(function()
			if entry.state == "claim" then
				emit("claim", entry.id)
			end
		end)
		claim.Parent = made
	end
	return made
end

function QuestsPanel.render(screen: QuestsView.Screen)
	local list = parts.list
	if not list then
		return
	end
	currentTab = screen.tab
	parts.info.Text = screen.info
	parts.dailyCaption.Text = string.format(TEXT.daily, screen.daily.done, screen.daily.total)
	parts.weeklyCaption.Text = string.format(TEXT.weekly, screen.weekly.done, screen.weekly.total)
	parts.dailyTab.BackgroundColor3 = if screen.tab == "daily" then LOOK.tabOn else LOOK.tabOff
	parts.weeklyTab.BackgroundColor3 = if screen.tab == "weekly" then LOOK.tabOn else LOOK.tabOff
	parts.historyTab.BackgroundColor3 = if screen.tab == "history" then LOOK.tabOn else LOOK.tabOff
	-- The rows only when they change (the countdown ticks every second).
	local key = QuestsView.key(screen)
	if key == lastKey then
		return
	end
	lastKey = key
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, entry in screen.rows do
		row(entry, order, parts.rowWidth).Parent = list
	end
end

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "QuestsPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.LayoutOrder = 1
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.fromOffset(inner, 42)
	local tabsLayout = Widgets.list(tabs, Enum.FillDirection.Horizontal, 10)
	tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local function tab(name: string, text: string, width: number, order: number): (TextButton, TextLabel)
		local made, _, caption = Widgets.button({
			name = name,
			size = Vector2.new(width, 42),
			color = LOOK.tabOff,
			text = text,
			textSize = 15,
			radius = 12,
			border = 4,
		})
		made.LayoutOrder = order
		made.Activated:Connect(function()
			lastKey = nil
			emit("tab", string.lower(name))
		end)
		made.Parent = tabs
		return made, caption
	end
	local dailyTab, dailyCaption = tab("Daily", "", 150, 1)
	local weeklyTab, weeklyCaption = tab("Weekly", "", 170, 2)
	local historyTab = tab("History", TEXT.history, 130, 3)
	local info = label("Info", "", 13, Theme.colors.muted, 4, tabs, true)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = info
	info.TextXAlignment = Enum.TextXAlignment.Right
	tabs.Parent = body

	local list = Instance.new("ScrollingFrame")
	list.Name = "Quests"
	list.LayoutOrder = 2
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromOffset(inner, LOOK.listHeight)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	local layout = Widgets.list(list, Enum.FillDirection.Vertical, 12)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	Widgets.padding(list, 6, 12, 6, 6)
	list.Parent = body
	label("Note", TEXT.note, 12, Theme.colors.muted, 3, body, true)

	parts = {
		list = list,
		info = info,
		dailyTab = dailyTab,
		weeklyTab = weeklyTab,
		historyTab = historyTab,
		dailyCaption = dailyCaption,
		weeklyCaption = weeklyCaption,
		rowWidth = inner - 18,
	}
	panel.Visible = false
	return panel
end

function QuestsPanel.open()
	if window then
		PanelHost.open(window)
	end
end

function QuestsPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests: each row as "text=state".
function QuestsPanel.texts(): { [string]: string }
	local rows = {}
	if parts.list then
		local frames: { Frame } = {}
		for _, child in parts.list:GetChildren() do
			if child:IsA("Frame") then
				table.insert(frames, child)
			end
		end
		table.sort(frames, function(a: Frame, b: Frame): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, frame in frames do
			local middle = frame:FindFirstChild("Middle")
			local text = middle and middle:FindFirstChild("Text")
			local state = if frame:FindFirstChild("State") then "claimed" elseif frame:FindFirstChild("Claim") then "button" else "?"
			table.insert(rows, `{if text and text:IsA("TextLabel") then text.Text else ""}={state}`)
		end
	end
	return {
		info = if parts.info then parts.info.Text else "",
		daily = if parts.dailyCaption then parts.dailyCaption.Text else "",
		weekly = if parts.weeklyCaption then parts.weeklyCaption.Text else "",
		rows = table.concat(rows, ","),
	}
end

function QuestsPanel.build(): Frame
	lastKey = nil
	currentTab = "daily"
	window = build()
	return window :: Frame
end

function QuestsPanel.init()
	QuestsPanel.build()
end

return QuestsPanel
