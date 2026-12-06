--!strict
--[[
	The layer where panels (windows) open: a darkened screen behind, one panel
	at a time, centred and scaled down on small screens like the HUD. Every
	menu panel opens through here, so they all behave the same:

	  PanelHost.open(panel, onClosed?)  shows it (closing any other)
	  PanelHost.close()                 the close button and the backdrop call it
	  PanelHost.isOpen(panel)

	While a panel is open, clicks never reach the world: the backdrop takes
	them (and closes the panel), the panel takes its own.
]]

local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local PanelHost = {}

local screen: ScreenGui? = nil
local slot: Frame? = nil
local current: GuiObject? = nil
local whenClosed: (() -> ())? = nil

function PanelHost.build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Panels"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- the backdrop covers the whole screen
	gui.DisplayOrder = 50 -- over the HUD and click feedback, under DataGate
	gui.Enabled = false

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Theme.colors.backdrop
	backdrop.BackgroundTransparency = Theme.backdropTransparency
	backdrop.BorderSizePixel = 0
	backdrop.Activated:Connect(function()
		PanelHost.close()
	end)
	backdrop.Parent = gui

	local frame = Instance.new("Frame")
	frame.Name = "Slot"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 2
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	frame.Parent = gui
	Widgets.autoScale(gui, function(s: number)
		scale.Scale = s
	end)

	screen = gui
	slot = frame
	return gui
end

function PanelHost.open(panel: GuiObject, onClosed: (() -> ())?)
	local gui, frame = screen, slot
	assert(gui and frame, "PanelHost.open before PanelHost was built")
	if current and current ~= panel then
		PanelHost.close()
	end
	panel.Parent = frame
	panel.Visible = true
	current = panel
	whenClosed = onClosed
	gui.Enabled = true
end

function PanelHost.close()
	local panel = current
	if not panel then
		return
	end
	panel.Visible = false
	current = nil
	if screen then
		screen.Enabled = false
	end
	local callback = whenClosed
	whenClosed = nil
	if callback then
		callback()
	end
end

function PanelHost.isOpen(panel: GuiObject): boolean
	return current == panel
end

function PanelHost.init()
	local gui = PanelHost.build()
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return PanelHost
