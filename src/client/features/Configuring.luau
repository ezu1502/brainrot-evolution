--!strict
--[[
	The Settings panel on the client (Phase 8). The server keeps the choice
	and checks the codes; this only asks and shows:
	  * the HUD's Settings button opens the panel; a switch asks SetSetting;
	    REDEEM asks RedeemCode;
	  * the SFX switch mutes the effects' group (ui/Sfx) at once;
	  * the Low Detail switch turns the costly sky effects off (DayNight,
	    Phase 11);
	  * the code's answer under the box, and "+N Trophies" when it gave some
	    (its potions show their own notice).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local Hud = require(script.Parent.Parent.ui.Hud)
local SettingsPanel = require(script.Parent.Parent.ui.SettingsPanel)
local PotionHud = require(script.Parent.Parent.ui.PotionHud)
local Sfx = require(script.Parent.Parent.ui.Sfx)
local DayNight = require(script.Parent.Parent.world.DayNight)

local Configuring = {}

-- Every switch's value now (defaults until the data arrives).
local function values(data: any): { [string]: boolean }
	local result = {}
	for _, entry in Stats.SETTINGS do
		result[entry.name] = if data then Stats.settingOf(data, entry.name) else entry.default
	end
	return result
end

local function current(): { [string]: boolean }
	local shown = ShownState.current()
	return values(shown and shown.data)
end

function Configuring.init()
	SettingsPanel.on("toggle", function(name: string)
		Net.send("SetSetting", name, not current()[name])
	end)
	SettingsPanel.on("redeem", function(text: string)
		Net.send("RedeemCode", text)
	end)
	Net.on("CodeResult", function(payload: any)
		if type(payload) ~= "table" or type(payload.status) ~= "string" then
			return
		end
		SettingsPanel.showResult(payload.status)
		local trophies = payload.trophies
		if type(trophies) == "table" and type(trophies.m) == "number" and type(trophies.e) == "number" then
			local amount = BigNum.new(trophies.m, trophies.e)
			if not BigNum.isZero(amount) then
				PotionHud.notice(string.format(Labels.rewards.gained, NumberFormat.short(amount)))
			end
		end
	end)
	local lastSettings: any = nil
	ShownState.subscribe(function(shown)
		local settings = shown.data and shown.data.settings
		if settings ~= lastSettings then
			lastSettings = settings
			local now = values(shown.data)
			SettingsPanel.render(now)
			Sfx.setOn(now.sfx)
			DayNight.setLowDetail(now.lowDetail)
		end
	end)
end

function Configuring.start()
	local button = Hud.button("settings")
	assert(button, "the HUD has no Settings button")
	button.Activated:Connect(function()
		SettingsPanel.render(current())
		SettingsPanel.open()
	end)
end

return table.freeze(Configuring)
