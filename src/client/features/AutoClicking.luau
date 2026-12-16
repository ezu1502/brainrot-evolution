--!strict
--[[
	The automatic clicks on the client: the auto-clickers and the passive
	clicks of a Training Pad.

	The auto-clickers. The server runs them (features/AutoClick);
	here the HUD buttons ask for a mode and the client shows the clicks at the
	same pace (Clicking.autoClick), so the Power rises smoothly instead of in
	jumps when the server's updates arrive.

	  Auto Click:  OFF <-> free (Balance.autoClick.free)
	  OP Auto:     OFF <-> op   (Balance.autoClick.op), if owned; until then
	               its chip shows the price (no paywall yet: see Entitlements)

	Only one runs at a time, and both are OFF on every join: on start the
	client asks for "off", which also brings the current state (opOwned).

	Requests go through input/LatestSender, so pressing a button many times
	never goes over the server's limit: the server always ends in the mode the
	button shows.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Pacer = require(ReplicatedStorage.Shared.core.Pacer)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Contract = require(ReplicatedStorage.Shared.net.Contract)
local Net = require(script.Parent.Parent.platform.Net)
local Store = require(script.Parent.Parent.platform.Store)
local LatestSender = require(script.Parent.Parent.input.LatestSender)
local ShownState = require(script.Parent.Parent.state.ShownState)
local Hud = require(script.Parent.Parent.ui.Hud)
local Clicking = require(script.Parent.Clicking)

type Mode = "off" | "free" | "op"

-- Same cap as the server: a frozen client does not pour out clicks after.
local MAX_STEP = 1

local AutoClicking = {}

local mode: Mode = "off"
local opOwned = false
local pacer: Pacer.Pacer? = nil

local requests = LatestSender.new(1 / Contract.toServer.SetAutoClick.perSecond, function(wanted: string)
	Net.send("SetAutoClick", wanted)
end, os.clock, function(seconds: number, callback: () -> ())
	task.delay(seconds, callback)
end)

local function rateOf(which: Mode): number?
	if which == "free" then
		return Balance.autoClick.free.perSecond
	elseif which == "op" then
		return Balance.autoClick.op.perSecond
	end
	return nil
end

local function render()
	local text = Labels.hud
	Hud.setText("autoClick.chip", if mode == "free" then text.on else text.off)
	if opOwned then
		Hud.setText("opAuto.chip", if mode == "op" then text.on else text.off)
	else
		Hud.setText("opAuto.chip", Store.priceText("opAuto"))
	end
end

local function apply(newMode: Mode)
	if newMode ~= mode then
		mode = newMode
		local rate = rateOf(newMode)
		pacer = if rate then Pacer.new(rate, MAX_STEP) else nil
	end
	render()
end

local function request(which: Mode)
	-- Pressing the mode that is on turns it off.
	local wanted: Mode = if mode == which then "off" else which
	if wanted == "op" and not opOwned then
		Store.buy("opAuto") -- Roblox's purchase window (Phase 9)
		return
	end
	apply(wanted) -- shown at once; the server's answer settles it
	requests.push(wanted)
end

function AutoClicking.init()
	-- A Game Pass bought (or the test experience's free access turned off).
	Store.onChange(function()
		opOwned = Store.owns("opAuto")
		if not opOwned and mode == "op" then
			apply("off")
		end
		render()
	end)
	Net.on("AutoClickState", function(state: any)
		if type(state) ~= "table" then
			return
		end
		opOwned = state.opOwned == true
		if requests.holding() then
			-- This answers an older choice; the newer one is about to go.
			render()
			return
		end
		local serverMode = state.mode
		apply(if serverMode == "free" or serverMode == "op" then serverMode else "off")
	end)
end

function AutoClicking.start()
	local autoButton = Hud.button("autoClick")
	local opButton = Hud.button("opAuto")
	assert(autoButton and opButton, "the HUD has no auto-click buttons")
	autoButton.Activated:Connect(function()
		request("free")
	end)
	opButton.Activated:Connect(function()
		request("op")
	end)
	-- The pad's own clicks, shown at the server's pace while on one.
	local padPacer = Pacer.new(Balance.padPassive.perSecond, MAX_STEP)
	RunService.Heartbeat:Connect(function(dt: number)
		local shown = ShownState.current()
		if shown and shown.pad then
			for _ = 1, padPacer.step(dt) do
				Clicking.passiveClick()
			end
		else
			padPacer.reset()
		end
		local current = pacer
		if current then
			for _ = 1, current.step(dt) do
				Clicking.autoClick()
			end
		end
	end)
	-- Every join starts OFF; the answer also tells whether OP is owned.
	requests.push("off")
end

return table.freeze(AutoClicking)
