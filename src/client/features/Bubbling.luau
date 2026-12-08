--!strict
--[[
	Power bubbles on the client: the server's bubbles appear on screen
	(ui/BubbleLayer); clicking one asks the server to collect it and shows the
	gain at once (state/PlayerStats), the server deciding whether it counts.

	The auto-clickers never pop bubbles. TODO (to decide): popping them with a
	gamepad (a button combination or R3); only mouse and touch reach one today.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Net = require(script.Parent.Parent.platform.Net)
local PlayerStats = require(script.Parent.Parent.state.PlayerStats)
local BubbleLayer = require(script.Parent.Parent.ui.BubbleLayer)

local Bubbling = {}

local function collect(id: number, multiplier: number)
	if not PlayerStats.ready() then
		return
	end
	Net.send("CollectBubble", id)
	local gain = PlayerStats.predict(multiplier)
	if gain then
		BubbleLayer.pop(id, string.format(Labels.bubble.gain, NumberFormat.short(gain)))
	end
end

function Bubbling.init()
	Net.on("BubbleSpawned", function(bubble: any)
		if type(bubble) == "table" then
			BubbleLayer.add(bubble.id, bubble.multiplier, bubble.lifetime, os.clock())
		end
	end)
	Net.on("BubblesCleared", function()
		BubbleLayer.clear()
	end)
	BubbleLayer.onPress(collect)
end

function Bubbling.start()
	RunService.RenderStepped:Connect(function()
		BubbleLayer.update(os.clock())
	end)
end

return table.freeze(Bubbling)
