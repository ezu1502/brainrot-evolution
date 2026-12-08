--!strict
--[[
	What a player has bought: the only place that answers it, so putting a
	paywall in front of something is a change here, not in the features.

	  Entitlements.has(player, "opAuto") -> boolean

	TEMPORARY (phase 3, until monetization): everything listed in
	FREE_FOR_TESTING is granted to everyone. Before the game is public, each
	entry must become a real check (e.g. MarketplaceService:UserOwnsGamePassAsync
	with a cache), and this table must be empty. The README lists it as pending.
]]

local Entitlements = {}

local FREE_FOR_TESTING: { [string]: boolean } = {
	opAuto = true, -- the 20 Hz OP auto-clicker
}

function Entitlements.has(_player: Player, entitlement: string): boolean
	return FREE_FOR_TESTING[entitlement] == true
end

return table.freeze(Entitlements)
