--!strict
--[[
	The codes players can redeem at the end of the Settings panel (Phase 8,
	decided 2026-12-14). SERVER ONLY on purpose: anything in ReplicatedStorage
	(Balance included) reaches every player's computer, and a secret code
	there could be read.

	One row per code:
	  code    what the player types (case and spaces around it do not
	          matter); saved as redeemed: NEVER change a code once released
	          (add a new one instead)
	  reward  as in Balance.rewards: { trophies? (times the best Stage's
	          Return Pad), potions? }
	  ends    optional unix time (UTC) after which it no longer works

	PROVISIONAL codes, for testing: the real ones come with the launch.
]]

return table.freeze({
	table.freeze({
		code = "BRAINROT",
		reward = table.freeze({ trophies = 3, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 600 }) }) }),
	}),
	table.freeze({
		code = "SAHUR",
		reward = table.freeze({ potions = table.freeze({ table.freeze({ kind = "power", seconds = 900 }) }) }),
	}),
})
