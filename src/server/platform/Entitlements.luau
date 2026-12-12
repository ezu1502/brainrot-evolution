--!strict
--[[
	What a player has bought: the only place that answers it, so putting a
	paywall in front of something is a change here, not in the features.

	  Entitlements.has(player, "opAuto") -> boolean
	  Entitlements.new(universeId)        the same rules for another universe
	                                      (tests)

	TEMPORARY (phase 3, until monetization): in the TEST experience only,
	everything listed in FREE_FOR_TESTING is granted to everyone. Any other
	experience, the public game included, grants nothing, so the free access
	cannot leak by publishing. With monetization each entry becomes a real
	check (e.g. MarketplaceService:UserOwnsGamePassAsync with a cache).
]]

-- "Brainrot - Dev Test". A universe id is public, not a secret.
local TEST_UNIVERSES: { [number]: boolean } = {
	[10780131646] = true,
}

local FREE_FOR_TESTING: { [string]: boolean } = {
	opAuto = true, -- the 20 Hz OP auto-clicker
	revive = true, -- "You Died!": back on the spot
	clearStage = true, -- "You Died!": the rest of the horde defeated
	returnPad2x = true, -- the Return Pad that pays 2x
	returnPad10x = true, -- the Return Pad that pays 10x
	testTools = true, -- set Power or Rebirths for a session (never saved)
	autoHatch = true, -- eggs opened one after another (Phase 7)
}

local Entitlements = {}

function Entitlements.new(universeId: number)
	local testing = TEST_UNIVERSES[universeId] == true

	local entitlements = {}

	function entitlements.has(_player: Player, entitlement: string): boolean
		return testing and FREE_FOR_TESTING[entitlement] == true
	end

	return table.freeze(entitlements)
end

Entitlements.has = Entitlements.new(game.GameId).has

return table.freeze(Entitlements)
