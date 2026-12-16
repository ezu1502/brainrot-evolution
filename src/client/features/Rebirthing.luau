--!strict
--[[
	The Rebirth on the client: the HUD's Rebirth button opens the panel; the
	panel's confirmation sends the request; the server decides. Also keeps the
	HUD's Rebirth counter and the progress badge on the Rebirth button up to
	date.

	While the player is on a run through the Stages the button is locked
	(Journeying) and opens nothing; the server refuses a Rebirth then too.

	After a request the button waits ("...") until the server's Rebirth count
	goes up, then the panel closes; if nothing comes in WAIT_LIMIT seconds
	(the server refused, e.g. the Power changed meanwhile) it is usable again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local RebirthView = require(script.Parent.Parent.state.RebirthView)
local Hud = require(script.Parent.Parent.ui.Hud)
local RebirthPanel = require(script.Parent.Parent.ui.RebirthPanel)
local Store = require(script.Parent.Parent.platform.Store)

local WAIT_LIMIT = 3

local Rebirthing = {}

local latest: ShownState.Shown? = nil
local waitingFrom: number? = nil -- the Rebirth count when the request left
local waitToken = 0

local function viewNow(): RebirthView.View?
	local shown = latest
	if not shown or not shown.power or not shown.data then
		return nil
	end
	return RebirthView.of(shown.power, shown.data, shown.status)
end

local function render()
	local view = viewNow()
	if not view then
		return
	end
	if waitingFrom and view.rebirths > waitingFrom then
		waitingFrom = nil
		RebirthPanel.close()
	end
	Hud.setText("rebirths", NumberFormat.short(BigNum.fromNumber(view.rebirths)))
	Hud.setText("rebirth.badge", RebirthView.percentText(view.progress))
	RebirthPanel.show(view, waitingFrom ~= nil)
end

local function confirm()
	local view = viewNow()
	if not view or not view.ready or waitingFrom then
		return
	end
	Net.send("Rebirth")
	waitingFrom = view.rebirths
	waitToken += 1
	local token = waitToken
	task.delay(WAIT_LIMIT, function()
		if waitToken == token and waitingFrom then
			waitingFrom = nil
			render()
		end
	end)
	render()
end

function Rebirthing.init()
	ShownState.subscribe(function(shown: ShownState.Shown)
		latest = shown
		render()
	end)
	RebirthPanel.onConfirm(confirm)
end

function Rebirthing.start()
	-- Skip Rebirth (Robux, Phase 9): a Rebirth with no reset, bought here.
	local skip = RebirthPanel.button("skipRebirth")
	if skip then
		skip.Activated:Connect(function()
			Store.buy("skipRebirth")
		end)
	end
	local button = Hud.button("rebirth")
	assert(button, "the HUD has no Rebirth button")
	button.Activated:Connect(function()
		if Hud.isLocked("rebirth") then
			return
		end
		render()
		RebirthPanel.open()
	end)
end

return table.freeze(Rebirthing)
