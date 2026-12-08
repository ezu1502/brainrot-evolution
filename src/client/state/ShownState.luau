--!strict
--[[
	What the client shows about the player right now: the Power on screen (the
	server's Power plus predicted clicks) and the latest data and status from
	the server. PlayerStats publishes it; everything that displays stats
	subscribes, so the HUD, badges and panels always agree.

	  ShownState.publish(shown)       (PlayerStats only)
	  ShownState.subscribe(listener)  called now with the latest, then on change
	  ShownState.current()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)

export type Shown = {
	power: BigNum.BigNum?, -- nil until the first data arrives
	data: any?, -- the server's data (read-only)
	status: string?, -- the server's status: "ready", "loading", "paused"...
	pad: number?, -- the Training Pad the player is on, as the server says
}

local ShownState = {}

local listeners: { (Shown) -> () } = {}
local latest: Shown? = nil

function ShownState.publish(shown: Shown)
	latest = shown
	for _, listener in listeners do
		listener(shown)
	end
end

function ShownState.subscribe(listener: (Shown) -> ())
	table.insert(listeners, listener)
	if latest then
		listener(latest)
	end
end

function ShownState.current(): Shown?
	return latest
end

return table.freeze(ShownState)
