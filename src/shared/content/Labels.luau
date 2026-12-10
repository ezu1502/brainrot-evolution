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
