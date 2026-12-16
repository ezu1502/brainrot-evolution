--!strict
--[[
	The TELEPORT button on the client: it opens the panel; picking an open
	destination asks the server (Teleport) and closes the panel. The server
	decides and moves the character. The panel follows the catalog the server
	sends on joining and the player's highest Stage cleared (from the data).
	The button itself is hidden during a run (Journeying).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local Hud = require(script.Parent.Parent.ui.Hud)
local TeleportPanel = require(script.Parent.Parent.ui.TeleportPanel)
local Store = require(script.Parent.Parent.platform.Store)

-- The Stages the map has (from the catalog), for Skip Stage.
local stagesInMap: { [number]: boolean } = {}

local Teleporting = {}

local function highestNow(): number
	local shown = ShownState.current()
	local data = shown and shown.data
	return if data then Stats.highestStageClearedOf(data) else 0
end

local function bonusNow(): number
	local shown = ShownState.current()
	local data = shown and shown.data
	return if data then Stats.trophyBonusOf(data) else 1
end

local function onCatalog(payload: any)
	if type(payload) ~= "table" or type(payload.worlds) ~= "table" then
		return
	end
	local worlds = {}
	for _, world in payload.worlds do
		if type(world) == "table" and type(world.id) == "string" and type(world.destinations) == "table" then
			local list = {}
			for _, entry in world.destinations do
				if
					type(entry) == "table"
					and type(entry.id) == "string"
					and type(entry.kind) == "string"
					and type(entry.index) == "number"
				then
					table.insert(list, { id = entry.id, kind = entry.kind, index = entry.index })
				end
			end
			table.insert(worlds, { id = world.id, destinations = list })
		end
	end
	table.clear(stagesInMap)
	for _, world in worlds do
		for _, entry in world.destinations do
			if entry.kind == "stage" then
				stagesInMap[entry.index] = true
			end
		end
	end
	TeleportPanel.setCatalog({ worlds = worlds })
	TeleportPanel.render(highestNow(), bonusNow())
end

-- Skip Stage (Robux, Phase 9): to the next Stage not yet unlocked (the
-- server decides; this only shows where and the price, or a kept credit).
local function skipTarget(): number?
	local target = highestNow() + 2
	return if stagesInMap[target] then target else nil
end

local function creditsNow(): number
	local shown = ShownState.current()
	return if shown and shown.data then Stats.creditsOf(shown.data, "skipStage") else 0
end

local function renderSkip()
	local target = skipTarget()
	if target == nil then
		TeleportPanel.setSkip(nil)
		return
	end
	local credits = creditsNow()
	local chip = if credits > 0 then string.format(Labels.store.use, credits) else Store.priceText("skipStage")
	TeleportPanel.setSkip(string.format(Labels.teleport.skip, target), chip)
end

function Teleporting.init()
	Net.on("TeleportCatalog", onCatalog)
	ShownState.subscribe(function()
		TeleportPanel.render(highestNow(), bonusNow())
		renderSkip()
	end)
	TeleportPanel.onSkip(function()
		if creditsNow() > 0 then
			Net.send("UseCredit", "skipStage")
			TeleportPanel.close()
		else
			Store.buy("skipStage")
		end
	end)
	TeleportPanel.onChoose(function(id: string)
		Net.send("Teleport", id)
		TeleportPanel.close()
	end)
end

function Teleporting.start()
	local button = Hud.button("teleport")
	assert(button, "the HUD has no TELEPORT button")
	button.Activated:Connect(function()
		TeleportPanel.render(highestNow(), bonusNow())
		renderSkip()
		TeleportPanel.open()
	end)
end

return table.freeze(Teleporting)
