--!strict
--[[
	What is sold for Robux (Phase 9, decided 2026-12-15). Shared: the client
	shows the prices and opens Roblox's purchase prompt with the ids; the
	server decides what each purchase gives (never trust the client).

	  passes    Game Passes (bought once, kept forever), by key: the key is
	            also the Entitlements name the game asks for ("opAuto").
	  products  Developer Products (bought again and again), by key.
	  Each row: price (Robux, PROVISIONAL: the price set on Roblox is what
	  counts; keep them the same) and name (shown).
	  ids       by universe (game.GameId): the Roblox id of each pass and
	            product, created on Roblox for that game (the Dev Test and the
	            public game are separate). 0 or missing: not created yet, not
	            sold there.

	Not secret: anyone can see a game's passes and products.
]]

return table.freeze({
	passes = table.freeze({
		opAuto = table.freeze({ price = 249, name = "OP Auto" }),
		autoHatch = table.freeze({ price = 149, name = "Auto Hatch" }),
		returnPad2x = table.freeze({ price = 99, name = "Return Pad 2x" }),
		returnPad10x = table.freeze({ price = 399, name = "Return Pad 10x" }),
		autoRebirth = table.freeze({ price = 199, name = "Auto Rebirth" }),
		petSlot6 = table.freeze({ price = 149, name = "Pet Slot 6" }),
		petSlot7 = table.freeze({ price = 249, name = "Pet Slot 7" }),
		powerX2 = table.freeze({ price = 299, name = "x2 Power" }),
		trophiesX2 = table.freeze({ price = 249, name = "x2 Trophies" }),
		luckX2 = table.freeze({ price = 199, name = "x2 Luck" }),
	}),
	products = table.freeze({
		skipRebirth = table.freeze({ price = 49, name = "Skip Rebirth" }),
		revive = table.freeze({ price = 15, name = "Revive" }),
		clearStage = table.freeze({ price = 25, name = "Clear This Stage" }),
		restoreStreak = table.freeze({ price = 29, name = "Restore Streak" }),
		skipStage = table.freeze({ price = 35, name = "Skip Stage" }),
	}),
	ids = table.freeze({
		-- "Brainrot - Dev Test". Filled when the items are created (step 2).
		[10780131646] = table.freeze({ passes = table.freeze({}), products = table.freeze({}) }),
	}),
})
