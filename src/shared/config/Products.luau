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
	  shelf     the Game Passes in the SHOP, in order (the exclusive trails
	            and the paid eggs follow, from Balance)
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
		-- The exclusive trails (decided 2026-12-16): which trail each gives
		-- is in Balance.trails (pass).
		trailRoyalVelvet = table.freeze({ price = 149, name = "Royal Velvet" }),
		trailGoldenComet = table.freeze({ price = 299, name = "Golden Comet" }),
		trailAuroraCrown = table.freeze({ price = 499, name = "Aurora Crown" }),
		-- No x2 Luck pass (decided 2026-12-16): Luck bought with Robux would
		-- make the Trophy eggs and the titles paid random items. Luck comes
		-- only from potions earned in the game.
	}),
	products = table.freeze({
		skipRebirth = table.freeze({ price = 49, name = "Skip Rebirth" }),
		revive = table.freeze({ price = 15, name = "Revive" }),
		clearStage = table.freeze({ price = 25, name = "Clear This Stage" }),
		restoreStreak = table.freeze({ price = 29, name = "Restore Streak" }),
		skipStage = table.freeze({ price = 35, name = "Skip Stage" }),
		-- Paid eggs (Phase 9): which egg and how many are in Balance.pets.eggs.
		royalEgg = table.freeze({ price = 49, name = "Royal Egg" }),
		royalEgg3 = table.freeze({ price = 129, name = "3 Royal Eggs" }),
		celestialEgg = table.freeze({ price = 99, name = "Celestial Egg" }),
		celestialEgg3 = table.freeze({ price = 259, name = "3 Celestial Eggs" }),
	}),
	shelf = table.freeze({
		"powerX2",
		"trophiesX2",
		"opAuto",
		"autoHatch",
		"autoRebirth",
		"petSlot6",
		"petSlot7",
		"returnPad2x",
		"returnPad10x",
	}),
	ids = table.freeze({
		-- "Brainrot - Dev Test". Filled when the items are created (step 2).
		[10780131646] = table.freeze({ passes = table.freeze({}), products = table.freeze({}) }),
	}),
})
