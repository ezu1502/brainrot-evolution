--!strict
--[[
	Texts shown to the player for game concepts. The code always says `power`;
	what the player reads comes from here, so renaming a stat is one edit.
]]

return table.freeze({
	power = "Power",
	level = "Lvl.",
	-- HUD buttons and counters.
	hud = table.freeze({
		rebirths = "Rebirths",
		trophies = "Trophies",
		teleport = "TELEPORT",
		rewards = "Rewards",
		quests = "Quests",
		settings = "Settings",
		upgrades = "Upgrades",
		titles = "Titles",
		rebirth = "Rebirth",
		pets = "Pets",
		trails = "Trails",
		shop = "Shop",
		multiplier = "Multiplier",
		opAuto = "OP Auto",
		autoClick = "Auto Click",
		on = "ON",
		off = "OFF",
		opPrice = "R$ [price]", -- shown on OP Auto until it is owned
	}),
	-- Training Pads: the floating text over each pad, and the passive gain
	-- shown beside the Power. %s is replaced by a number.
	pad = table.freeze({
		multiplier = "X%s POWER",
		rebirths = "%s Rebirths",
		rate = "+%s/s",
		best = "BEST", -- tag over the best unlocked pad
	}),
	-- Power bubbles: what a bubble says and the gain of popping it.
	bubble = table.freeze({
		multiplier = "x%s",
		gain = "+%s",
	}),
	-- Fighting in the Stages. %d / %s are replaced by a number.
	combat = table.freeze({
		stage = "STAGE %d",
		light = "LMB Light",
		heavy = "RMB Heavy",
		lightTouch = "Light", -- touch screens: the buttons are tapped
		heavyTouch = "Heavy",
		damage = "-%s",
		seconds = "%.1f",
		health = "HP",
		healthValue = "%s / %s",
		regen = "+%d%%/s",
	}),
	-- The run through the Stages. %d / %s are replaced by numbers.
	journey = table.freeze({
		stageClear = "STAGE %d CLEAR!",
		nextUnlocked = "Stage %d unlocked  -  Return Pad: +%s Trophies",
		lastCleared = "Return Pad: +%s Trophies",
		panelCleared = "STAGE %d CLEAR",
		trophiesGain = "+%s",
		trophies = "TROPHIES",
		source = "Stage %d  -  Return Pad x%s",
		padReward = "+%s",
		padLocked = "🔒",
		locked = "🔒",
		bossBar = "BOSS",
		bossDefeated = "BOSS DEFEATED!",
		bossReward = "+%s Trophies now",
		bossPad = "Stage %d clear  -  Return Pad: +%s Trophies",
	}),
	-- The TELEPORT panel. %d / %s are replaced by numbers.
	-- The Upgrades panel (Phase 5). One entry per Upgrade id of
	-- Balance.upgrades: its name, a short description and how its value
	-- reads (`value` is a string.format pattern for the number; with
	-- `short`, the number is written like the Power, e.g. "x1.04M"). An
	-- Upgrade with no entry still shows, under its id.
	upgrades = table.freeze({
		title = "UPGRADES",
		trophies = "%s Trophies",
		note = "Upgrades stay after a Rebirth",
		level = "Lv. %d",
		max = "MAX",
		items = table.freeze({
			damage = table.freeze({ name = "Damage", description = "Strike damage", value = "%.1fx" }),
			attackSpeed = table.freeze({ name = "Attack Speed", description = "Wait between strikes", value = "%.2fs" }),
			maxHealth = table.freeze({ name = "Max Health", description = "Health in the Stages", value = "%.1fx" }),
			moveSpeed = table.freeze({ name = "Movement Speed", description = "Walking speed", value = "%d" }),
			trophyBonus = table.freeze({ name = "Trophy Bonus", description = "Trophies from Stages and bosses", value = "%.1fx" }),
			globalMultiplier = table.freeze({ name = "Global Multiplier", description = "All the Power you gain", value = "x%s", short = true }),
		}),
	}),
	-- The Brainrots (Phase 6): the E buttons, the podium panels and the
	-- banner. `names` gives each Brainrot id its shown name (the user's list,
	-- 11/12/2026, in podium order; see CATALOGO.md); one with no entry shows
	-- its id. Renaming one is editing its text here: saved data keeps ids.
	brainrots = table.freeze({
		buy = "Hold to Buy",
		equip = "Equip",
		equipped = "EQUIPPED",
		owned = "OWNED",
		perClick = "+%s / click",
		unlocked = "Unlocked %s!",
		names = table.freeze({
			brainrot01 = "Trippi Troppi",
			brainrot02 = "Bombombini Gusini",
			brainrot03 = "Pot Hotspot",
			brainrot04 = "Blueberrini Octopussini",
			brainrot05 = "Cacto Hipopotamo",
			brainrot06 = "Zibra Zubra Zibralini",
			brainrot07 = "Cocofanto Elefanto",
			brainrot08 = "Glorbo Fruttodrillo",
			brainrot09 = "Espressona Signora",
			brainrot10 = "Orangutini Ananasini",
			brainrot11 = "Girafa Celeste",
			brainrot12 = "Burbaloni Luliloli",
			brainrot13 = "Tric Trac Baraboom",
			brainrot14 = "Cappuccino Assassino",
			brainrot15 = "Bombardiro Crocodillo",
		}),
	}),
	-- Rarities (Phase 7): shown names.
	rarities = table.freeze({
		common = "Common",
		rare = "Rare",
		epic = "Epic",
		legendary = "Legendary",
		mythic = "Mythic",
		secret = "Secret",
	}),
	-- Pets (Phase 7). `names`: provisional until the user's list.
	pets = table.freeze({
		openCount = "Open %d",
		autoHatch = "Auto Hatch",
		autoHatchPrice = "R$ [price]", -- shown until Auto Hatch is owned
		hidden = "???",
		title = "PETS",
		equipped = "Equipped %d / %d",
		bonus = "Pets: x%s",
		equipBest = "EQUIP BEST",
		equip = "EQUIP",
		unequip = "UNEQUIP",
		sell = "SELL",
		inventory = "Inventory %d / %d",
		empty = "No pets yet: open an egg!",
		fuserTitle = "PET FUSER",
		fuse = "FUSE",
		fuseHint = "5 equal pets make 1 REQUIEM (x3). 5 equal Requiems make 1 GALAXY (x12).",
		fuseNone = "You need 5 equal pets to fuse.",
		fuseInto = "5 > 1 %s",
		youGot = "You got %s!",
		youGotMany = "You got %d pets!",
		lucky = "%s got a %s pet: %s!",
		luckyHidden = "?????",
		-- Tier names (normal shows none).
		tiers = table.freeze({ "", "REQUIEM", "GALAXY" }),
		names = table.freeze({
			pet01 = "Pet 1",
			pet02 = "Pet 2",
			pet03 = "Pet 3",
			pet04 = "Pet 4",
			pet05 = "Pet 5",
			pet06 = "Pet 6",
			pet07 = "Pet 7",
			pet08 = "Pet 8",
			pet09 = "Pet 9",
			pet10 = "Pet 10",
			pet11 = "Pet 11",
			pet12 = "Pet 12",
			pet13 = "Pet 13",
			pet14 = "Pet 14",
			pet15 = "Pet 15",
			pet16 = "Pet 16",
			pet17 = "Pet 17",
			pet18 = "Pet 18",
		}),
		eggs = table.freeze({ egg1 = "Egg 1", egg2 = "Egg 2", egg3 = "Egg 3" }),
	}),
	teleport = table.freeze({
		title = "TELEPORT",
		stageCaption = "STAGE",
		power = "%s Power",
		trophies = "+%s Trophies",
		boss = "BOSS",
		locked = "🔒",
		rule = "Teleport to any Stage before the last one you cleared (Stage %d).",
		ruleNone = "Clear Stage 2 to unlock teleports.",
		-- Shown names of the worlds (the map's WorldId); others show the id.
		worlds = table.freeze({ World1 = "WORLD 1" }),
	}),
	-- The "You Died!" screen.
	death = table.freeze({
		title = "YOU DIED!",
		stage = "Stage %d",
		enemiesLeft = "Stage %d  -  %d enemies left",
		returnButton = "RETURN",
		revive = "REVIVE",
		clear = "CLEAR THIS STAGE",
		price = "R$ [price]",
	}),
	-- The Rebirth panel. %d is replaced by a number.
	rebirthPanel = table.freeze({
		title = "REBIRTH",
		description = "Rebirth resets your Power and Level,\nand multiplies your Power forever.",
		multiplier = "POWER MULTIPLIER",
		rebirths = "REBIRTHS",
		reachLevel = "Reach Level %d",
		confirm = "REBIRTH!",
		waiting = "...",
		skip = "Skip Rebirth",
		auto = "Auto Rebirth",
		price = "R$ [price]",
	}),
})
