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
		stages = "STAGES",
		rewards = "Rewards",
		quests = "Quests",
		settings = "Settings",
		upgrades = "Upgrades",
		titles = "Titles",
		rebirth = "Rebirth",
		pets = "Pets",
		trails = "Trails",
		shop = "Shop",
		multiplier = "Multiplicador",
		opAuto = "OP Auto",
		autoClick = "Auto Click",
	}),
})
