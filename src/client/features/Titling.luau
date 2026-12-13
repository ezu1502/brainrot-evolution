--!strict
--[[
	Titles on the client (Phase 7). The server decides everything; this only
	asks and shows:
	  * the HUD's Titles button opens the TITLES panel (board 22): ROLL asks
	    RollTitle, Auto Roll asks SetAutoRoll, a title's press asks
	    TitleEquip or TitleUnequip;
	  * each roll's result in the panel, and a banner only for a new best
	    title (decided 2026-12-12: with Auto Roll, one per new title would
	    be too many);
	  * other players' big rolls (LuckyRoll of kind "title").
	The titles over everyone's heads are client/world/TitleTags.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Titles = require(ReplicatedStorage.Shared.rules.Titles)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local TitlesView = require(script.Parent.Parent.state.TitlesView)
local Hud = require(script.Parent.Parent.ui.Hud)
local TitlesPanel = require(script.Parent.Parent.ui.TitlesPanel)
local PetMoments = require(script.Parent.Parent.ui.PetMoments)
local Banner = require(script.Parent.Parent.ui.Banner)

local Titling = {}

local autoRoll = false
local lastTitles: any = nil
local lastCanRoll: boolean? = nil

local function render(shown: any)
	if shown and shown.data then
		local screen = TitlesView.screen(shown.data, shown.status)
		lastCanRoll = screen.canRoll
		TitlesPanel.render(screen)
	end
end

function Titling.init()
	TitlesPanel.on("roll", function()
		Net.send("RollTitle")
	end)
	TitlesPanel.on("autoRoll", function()
		Net.send("SetAutoRoll", not autoRoll)
	end)
	TitlesPanel.on("equip", function(id: string)
		Net.send("TitleEquip", id)
	end)
	TitlesPanel.on("unequip", function()
		Net.send("TitleUnequip")
	end)
	Net.on("TitleRolled", function(payload: any)
		if type(payload) ~= "table" or type(payload.id) ~= "string" or not Titles.default.has(payload.id) then
			return
		end
		local id: string = payload.id
		local name = TitlesView.nameOf(id)
		local rarity = Titles.default.title(id).rarity
		TitlesPanel.showRoll(name, rarity, payload.new == true)
		if payload.best == true then
			Banner.titleUnlocked(name, Titles.default.multiplierOf(id))
		end
	end)
	Net.on("AutoRollState", function(payload: any)
		if type(payload) == "table" then
			autoRoll = payload.on == true
			TitlesPanel.setAutoRoll(autoRoll)
		end
	end)
	Net.on("LuckyRoll", function(payload: any)
		if type(payload) == "table" and payload.kind == "title" and type(payload.name) == "string" and type(payload.rarity) == "string" then
			local item = if type(payload.item) == "string" then TitlesView.nameOf(payload.item) else nil
			PetMoments.announce(payload.name, payload.rarity, item, "title")
		end
	end)
	-- The panel follows the titles and whether a roll can be paid (the
	-- Trophies change all the time: only a change of that redraws).
	ShownState.subscribe(function(shown)
		local data = shown.data
		if data == nil or not TitlesPanel.isOpen() then
			return
		end
		if data.titles ~= lastTitles then
			lastTitles = data.titles
			render(shown)
		elseif TitlesView.canRoll(data, shown.status) ~= lastCanRoll then
			render(shown)
		end
	end)
end

function Titling.start()
	local button = Hud.button("titles")
	assert(button, "the HUD has no Titles button")
	button.Activated:Connect(function()
		local shown = ShownState.current()
		if shown and shown.data then
			lastTitles = shown.data.titles
			render(shown)
			TitlesPanel.open()
		end
	end)
end

return table.freeze(Titling)
