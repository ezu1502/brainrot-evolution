--!strict
--[[
	The Upgrades on the client (Phase 5): the HUD's Upgrades button opens the
	panel; a gold button asks the server to buy one level (BuyUpgrade). The
	server decides; the new Trophies and level come back with the player's
	data, and the panel follows it while open. Nothing is predicted: what the
	panel shows is always what the server has.

	Buying is allowed anywhere, a run included.
]]

local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local UpgradesView = require(script.Parent.Parent.state.UpgradesView)
local Hud = require(script.Parent.Parent.ui.Hud)
local UpgradesPanel = require(script.Parent.Parent.ui.UpgradesPanel)

local Upgrading = {}

local function render(): boolean
	local shown = ShownState.current()
	if not shown or not shown.data then
		return false
	end
	UpgradesPanel.render(UpgradesView.of(shown.data, shown.status))
	return true
end

function Upgrading.init()
	ShownState.subscribe(function()
		if UpgradesPanel.isOpen() then
			render()
		end
	end)
	UpgradesPanel.onBuy(function(id: string)
		Net.send("BuyUpgrade", id)
	end)
end

function Upgrading.start()
	local button = Hud.button("upgrades")
	assert(button, "the HUD has no Upgrades button")
	button.Activated:Connect(function()
		if render() then
			UpgradesPanel.open()
		end
	end)
end

return table.freeze(Upgrading)
