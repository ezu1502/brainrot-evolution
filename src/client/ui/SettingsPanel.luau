--!strict
--[[
	The SETTINGS panel (Phase 8, described in note n14 of the canvas): one
	ON/OFF row per switch (Stats.SETTINGS: Music, Sound effects, Low Detail
	Mode, other players' big rolls; added 2026-12-15) and, at the END of the
	page, CODES (a text box, REDEEM and the answer under it). It only draws
	and reports presses; client/features/Configuring asks the server.

	  SettingsPanel.render(values) / open() / isOpen()   values: { [name] = on }
	  SettingsPanel.showResult(status)     "ok", "invalid" or "used"
	  SettingsPanel.on(action, callback)   "toggle"(name), "redeem"(text)
	  SettingsPanel.press(action, ...)     (tests) runs a press
	  SettingsPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.settings, texts in Labels.settings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.settings
local TEXT = Labels.settings
local INK = Theme.colors.ink

local SettingsPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local parts: any = {}

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function SettingsPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function SettingsPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function row(name: string, order: number, parent: Instance, width: number): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.LayoutOrder = order
	made.BackgroundTransparency = 1
	made.Size = UDim2.fromOffset(width, 48)
	local layout = Widgets.list(made, Enum.FillDirection.Horizontal, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	made.Parent = parent
	return made
end

function SettingsPanel.render(values: { [string]: boolean })
	for name, switch in parts.switches or {} do
		local on = values[name] == true
		switch.caption.Text = if on then TEXT.on else TEXT.off
		switch.button.BackgroundColor3 = if on then LOOK.on else LOOK.off
	end
end

function SettingsPanel.showResult(status: string)
	local result = parts.result
	if not result then
		return
	end
	result.Text = (TEXT.results :: { [string]: string })[status] or status
	result.TextColor3 = if status == "ok" then LOOK.good else LOOK.bad
	result.Visible = true
	if status == "ok" and parts.box then
		parts.box.Text = ""
	end
end

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "SettingsPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local switches: { [string]: { button: TextButton, caption: TextLabel } } = {}
	for order, entry in Stats.SETTINGS do
		local switch = row(entry.name, order, body, inner)
		local name = Widgets.text({ name = "Name", text = (TEXT.switches :: { [string]: string })[entry.name] or entry.name, size = 17, color = INK })
		name.LayoutOrder = 1
		local fill = Instance.new("UIFlexItem")
		fill.FlexMode = Enum.UIFlexMode.Fill
		fill.Parent = name
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Parent = switch
		local toggle, _, toggleCaption = Widgets.button({
			name = "Toggle",
			size = Vector2.new(110, 42),
			color = LOOK.on,
			text = TEXT.on,
			textSize = 16,
			radius = 12,
			border = 4,
		})
		toggle.LayoutOrder = 2
		toggle.Activated:Connect(function()
			emit("toggle", entry.name)
		end)
		toggle.Parent = switch
		switches[entry.name] = { button = toggle, caption = toggleCaption }
	end

	-- At the end of the page (decided 2026-12-14): the codes.
	local heading = Widgets.text({ name = "CodesTitle", text = TEXT.codes, size = 20, color = INK })
	heading.LayoutOrder = 100
	heading.Parent = body
	local codes = row("Codes", 101, body, inner)
	local box = Instance.new("TextBox")
	box.Name = "Code"
	box.LayoutOrder = 1
	box.Size = UDim2.fromOffset(0, 44)
	box.BackgroundColor3 = Theme.colors.white
	box.ClearTextOnFocus = false
	box.PlaceholderText = TEXT.codeHint
	box.Text = ""
	box.Font = Theme.font
	box.TextSize = 18
	box.TextColor3 = INK
	box.PlaceholderColor3 = Theme.colors.muted
	local boxFill = Instance.new("UIFlexItem")
	boxFill.FlexMode = Enum.UIFlexMode.Fill
	boxFill.Parent = box
	Widgets.corner(box, UDim.new(0, 12))
	Widgets.border(box, 4)
	Widgets.padding(box, 12, 12)
	box.Parent = codes
	local redeem = Widgets.button({
		name = "Redeem",
		size = Vector2.new(140, 44),
		color = LOOK.redeem,
		text = TEXT.redeem,
		textSize = 16,
		radius = 12,
		border = 4,
	})
	redeem.LayoutOrder = 2
	local function send()
		local text = box.Text
		if string.match(text, "%S") then
			emit("redeem", text)
		end
	end
	redeem.Activated:Connect(send)
	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			send()
		end
	end)
	redeem.Parent = codes
	local result = Widgets.text({ name = "Result", text = "", size = 15, color = LOOK.good, bold = true })
	result.LayoutOrder = 102
	result.Visible = false
	result.Parent = body

	parts = { switches = switches, box = box, result = result }
	panel.Visible = false
	return panel
end

function SettingsPanel.open()
	if window then
		if parts.result then
			parts.result.Visible = false
		end
		PanelHost.open(window)
	end
end

function SettingsPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

function SettingsPanel.texts(): { [string]: string }
	local switches = {}
	for _, entry in Stats.SETTINGS do
		local switch = parts.switches and parts.switches[entry.name]
		table.insert(switches, `{entry.name}={if switch then switch.caption.Text else "?"}`)
	end
	return {
		switches = table.concat(switches, ","),
		result = if parts.result and parts.result.Visible then parts.result.Text else "",
	}
end

function SettingsPanel.build(): Frame
	window = build()
	return window :: Frame
end

function SettingsPanel.init()
	SettingsPanel.build()
end

return SettingsPanel
