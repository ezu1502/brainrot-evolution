--!strict
--[[
	Quests on the client (Phase 8). The server counts and decides; this only
	asks and shows:
	  * the HUD's Quests button opens the QUESTS panel (board 24); CLAIM asks
	    ClaimQuest; the tabs switch between daily, weekly and history;
	  * the red count on the Quests button: quests done, not claimed.
	The "+N Trophies" notice of a claim is client/features/Rewarding's.
]]

local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local QuestsView = require(script.Parent.Parent.state.QuestsView)
local Hud = require(script.Parent.Parent.ui.Hud)
local QuestsPanel = require(script.Parent.Parent.ui.QuestsPanel)

local REDRAW_EVERY = 0.5

local Questing = {}

local tab = "daily"

local function refresh()
	local shown = ShownState.current()
	if not shown or not shown.data or shown.data.quests == nil then
		return
	end
	local data = shown.data
	local now = os.time()
	Hud.setAlert("quests", QuestsView.waiting(data, now))
	if QuestsPanel.isOpen() then
		QuestsPanel.render(QuestsView.screen(data, shown.status, now, tab))
	end
end

function Questing.init()
	QuestsPanel.on("claim", function(id: string)
		Net.send("ClaimQuest", id)
	end)
	QuestsPanel.on("tab", function(name: string)
		tab = name
		refresh()
	end)
	-- No redraw on every data change (the Power changes many times a
	-- second): the twice-a-second loop is soon enough.
end

function Questing.start()
	local button = Hud.button("quests")
	assert(button, "the HUD has no Quests button")
	button.Activated:Connect(function()
		local shown = ShownState.current()
		if shown and shown.data then
			QuestsPanel.open()
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(REDRAW_EVERY)
			refresh()
		end
	end)
end

return table.freeze(Questing)
