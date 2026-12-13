--!strict
--[[
	Trails on the client (Phase 7). The server decides everything; this only
	asks and shows:
	  * the HUD's Trails button opens the TRAILS panel: BUY asks BuyTrail,
	    EQUIP asks TrailEquip, EQUIPPED (pressed) asks TrailUnequip;
	  * a banner when a trail is bought ("Unlocked trail: <name>!").
	The ribbons behind everyone are client/world/TrailVisuals.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trails = require(ReplicatedStorage.Shared.rules.Trails)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local TrailsView = require(script.Parent.Parent.state.TrailsView)
local Hud = require(script.Parent.Parent.ui.Hud)
local TrailsPanel = require(script.Parent.Parent.ui.TrailsPanel)
local Banner = require(script.Parent.Parent.ui.Banner)

local Trailing = {}

local lastKey: string? = nil

local function render(shown: any)
	if shown and shown.data then
		local screen = TrailsView.screen(shown.data, shown.status)
		local key = TrailsView.key(screen)
		if key ~= lastKey then
			lastKey = key
			TrailsPanel.render(screen)
		end
	end
end

function Trailing.init()
	TrailsPanel.on("buy", function(id: string)
		Net.send("BuyTrail", id)
	end)
	TrailsPanel.on("equip", function(id: string)
		Net.send("TrailEquip", id)
	end)
	TrailsPanel.on("unequip", function()
		Net.send("TrailUnequip")
	end)
	Net.on("TrailUnlocked", function(payload: any)
		local id = if type(payload) == "table" then payload.id else nil
		if type(id) == "string" and Trails.default.has(id) then
			Banner.trailUnlocked(TrailsView.nameOf(id), Trails.default.multiplierOf(id), Trails.default.titleLuckOf(id))
		end
	end)
	-- The panel follows the trails and what can be paid; it redraws only
	-- when what it shows changes (the Trophies change all the time).
	ShownState.subscribe(function(shown)
		if TrailsPanel.isOpen() then
			render(shown)
		end
	end)
end

function Trailing.start()
	local button = Hud.button("trails")
	assert(button, "the HUD has no Trails button")
	button.Activated:Connect(function()
		local shown = ShownState.current()
		if shown and shown.data then
			lastKey = nil
			render(shown)
			TrailsPanel.open()
		end
	end)
end

return table.freeze(Trailing)
