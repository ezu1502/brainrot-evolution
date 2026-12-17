--!strict
--[[
	Potions on the client (Phase 8). The server gives them and counts them
	down; this only shows them:
	  * the pills under the counters, ticking every second between the
	    server's countdowns (PotionHud, PotionsView);
	  * the short notice when one is given (PotionGranted);
	  * the Friends pill with them (Phase 10: friends in the server).
]]

local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local PotionsView = require(script.Parent.Parent.state.PotionsView)
local PotionHud = require(script.Parent.Parent.ui.PotionHud)
local Store = require(script.Parent.Parent.platform.Store)
local FriendsHere = require(script.Parent.Parent.state.FriendsHere)

local REDRAW_EVERY = 0.5

local Boosting = {}

-- The last potions section from the server and when it came.
local lastPotions: any = nil
local lastData: any = nil
local receivedAt = os.clock()

local function redraw()
	if lastData then
		PotionHud.render(PotionsView.active(lastData, os.clock() - receivedAt))
	else
		PotionHud.render({})
	end
end

function Boosting.init()
	-- The Store's "not on sale here" notice uses the same notices (Phase 9).
	Store.setNotice(PotionHud.notice)
	ShownState.subscribe(function(shown)
		local data = shown.data
		local potions = data and data.potions
		if potions ~= lastPotions then
			lastPotions = potions
			lastData = data
			receivedAt = os.clock()
			redraw()
		end
	end)
	Net.on("PotionGranted", function(payload: any)
		if type(payload) == "table" and type(payload.kind) == "string" and type(payload.seconds) == "number" then
			PotionHud.notice(PotionsView.granted(payload.kind, payload.seconds))
		end
	end)
end

function Boosting.start()
	-- The Friends pill (Phase 10).
	PotionHud.setFriends(FriendsHere.count())
	FriendsHere.onChange(function()
		PotionHud.setFriends(FriendsHere.count())
	end)
	task.spawn(function()
		while true do
			task.wait(REDRAW_EVERY)
			redraw()
		end
	end)
end

return table.freeze(Boosting)
