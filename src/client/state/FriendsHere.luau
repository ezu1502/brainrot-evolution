--!strict
--[[
	How many of the local player's friends play in this server (Phase 10),
	as the server counts them (the attribute FriendsHere). The client only
	reads it: for the click prediction, the multiplier shown and the HUD's
	Friends pill (Stats.friendsFactorOf).

	  FriendsHere.count() -> number    0 when unknown
	  FriendsHere.onChange(callback)
]]

local Players = game:GetService("Players")

local ATTRIBUTE = "FriendsHere"

local FriendsHere = {}

function FriendsHere.count(): number
	local player = Players.LocalPlayer
	local value = if player then player:GetAttribute(ATTRIBUTE) else nil
	return if type(value) == "number" and value >= 0 then value else 0
end

function FriendsHere.onChange(callback: () -> ())
	local player = Players.LocalPlayer
	if player then
		player:GetAttributeChangedSignal(ATTRIBUTE):Connect(callback)
	end
end

return table.freeze(FriendsHere)
