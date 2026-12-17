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
		-- Floating over each room's door (Phase 11).
		doorStage = "STAGE %d",
		doorPower = "Recommended Power: %s",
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
			petSlots = table.freeze({ name = "Equipped Pet Slots", description = "Pets that boost you at once", value = "%d" }),
			petLuck = table.freeze({ name = "Pet Luck", description = "Rarer pets from eggs", value = "%.2fx" }),
			titleLuck = table.freeze({ name = "Title Luck", description = "Rarer titles from rolls", value = "%.2fx" }),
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
	-- Pets (Phase 7).
	pets = table.freeze({
		openCount = "Open %d",
		autoHatch = "Auto Hatch",
		-- The paid eggs' card (Phase 9, canvas board 27).
		openPaid = "Open %d - %s",
		exclusive = "EXCLUSIVE",
		paidNote = "Every chance, Secret included. They add up to 100%.",
		useKept = "USE (%d)", -- eggs bought with a full inventory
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
		-- The user's list (2026-12-14), completed by Claude where it ran
		-- short (marked in CATALOGO.md); in egg order.
		names = table.freeze({
			pet01 = "Tiny Ladybug",
			pet19 = "Cockroach",
			pet02 = "Sleepy Owl",
			pet03 = "Crazy Squirrel",
			pet04 = "Golden Hamster",
			pet05 = "Wise Unicorn",
			pet06 = "Glitched Duck",
			pet07 = "Lazy Dog",
			pet20 = "Noisy Beetle",
			pet08 = "Quick Fox",
			pet09 = "Disco Frog",
			pet10 = "Thunder Goat",
			pet11 = "Cosmic Jellyfish",
			pet12 = "Void Penguin",
			pet13 = "Happy Lizard",
			pet21 = "Furious Pigeon",
			pet14 = "Grumpy Turtle",
			pet15 = "Jonathan",
			pet16 = "Neon Snake",
			pet17 = "Curious Fairy",
			pet18 = "Charles",
			-- Exclusive to the paid eggs (Phase 9, 2026-12-16).
			pet22 = "Velvet Panther",
			pet23 = "Crowned Peacock",
			pet24 = "Diamond Swan",
			pet25 = "Platinum Dragon",
			pet26 = "Eternal Phoenix",
			pet27 = "Lady Margaret",
		}),
		eggs = table.freeze({
			egg1 = "Egg 1",
			egg2 = "Egg 2",
			egg3 = "Egg 3",
			royalEgg = "Royal Egg",
			celestialEgg = "Celestial Egg",
		}),
	}),
	-- The REWARDS panel (Phase 8, board 23). %d and %s are replaced.
	rewards = table.freeze({
		title = "REWARDS",
		login = "DAILY LOGIN",
		loginInfo = "Day %d of %d  -  miss a day and it starts over  -  next day in %s",
		day = "DAY %d",
		claim = "CLAIM",
		claimed = "CLAIMED",
		playtime = "PLAYTIME REWARDS",
		playtimeInfo = "Three timers, each on its own",
		afk = "Away for a while (AFK): the timers run at %d%%",
		ready = "READY",
		progress = "%s / %s",
		trophies = "%s Trophies",
		potion = "%s %s",
		join = " + ",
		note = "A ready timer waits for CLAIM before it starts again. Trophies follow your best Stage.",
		gained = "+%s Trophies",
		restore = "Restore your day %d streak", -- Restore Streak (Robux, Phase 9)
		restoreButton = "RESTORE",
		timers = table.freeze({ every5 = "Every 5 min", every15 = "Every 15 min", every60 = "Every hour" }),
	}),
	-- The QUESTS panel (Phase 8, board 24). %d and %s are replaced.
	quests = table.freeze({
		title = "QUESTS",
		daily = "DAILY %d/%d",
		weekly = "WEEKLY %d/%d",
		history = "HISTORY",
		renewDaily = "New daily quests in %s",
		renewWeekly = "New weekly quests in %s",
		historyInfo = "One-time goals: the next ones appear as you go",
		claim = "CLAIM",
		claimed = "CLAIMED",
		progress = "%s / %s",
		note = "4 daily and 10 weekly quests, the same for everyone, new at 00:00 UTC (weekly: Mondays).",
		-- What a daily or weekly quest asks, by what it counts.
		counters = table.freeze({
			enemies = "Defeat %d enemies",
			stages = "Clear %d Stages",
			bosses = "Defeat %d bosses",
			padRewards = "Collect %d Return Pad rewards",
			eggs = "Open %d eggs",
			titleRolls = "Roll %d titles",
			clicks = "Click %d times",
			fusions = "Fuse pets %d times",
			playtime = "Claim %d playtime rewards",
		}),
		-- What a history quest asks, by what it reads.
		stats = table.freeze({
			rebirths = "Rebirth %d times",
			highestStage = "Clear Stage %d",
			brainrots = "Own %d Brainrots",
			pets = "Own %d pets",
			titles = "Own %d titles",
			trails = "Own %d trails",
			upgradeLevels = "Buy %d Upgrade levels",
		}),
	}),
	-- The SETTINGS panel (Phase 8, note n14 of the canvas).
	settings = table.freeze({
		title = "SETTINGS",
		-- The switches, by name (their order is Stats.SETTINGS').
		switches = table.freeze({
			music = "Music",
			sfx = "Sound effects",
			lowDetail = "Low Detail Mode (for slower devices)",
			announcements = "Show other players' big rolls",
		}),
		on = "ON",
		off = "OFF",
		codes = "CODES",
		codeHint = "Enter a code",
		redeem = "REDEEM",
		results = table.freeze({
			ok = "Code redeemed!",
			invalid = "Invalid code",
			used = "Already used",
		}),
	}),
	-- Robux purchases (Phase 9). Prices come from Shared.config.Products.
	store = table.freeze({
		price = "R$ %d",
		owned = "OWNED",
		notYet = "Purchases open when the game launches",
		thanks = "%s - thank you!",
		use = "USE (%d)", -- a purchase credit kept for later
	}),
	-- The FEEDBACK totem (Phase 10, canvas board 29).
	feedback = table.freeze({
		title = "FEEDBACK",
		intro = "Tell us what to improve, what you love or what broke!",
		label = "Your message",
		minimum = "At least %d characters",
		count = "%d / %d",
		reward = "Once a day: %s",
		send = "SEND",
		sending = "SENDING...",
		thanks = "Thanks! We read every one.",
		got = "You got: %s",
		again = "Come back in %s",
		prompt = "Send feedback",
		object = "Feedback",
		-- The server's answers (FeedbackResult), shown under the box.
		status = table.freeze({
			short = "Write a bit more, please.",
			long = "That is too long: make it shorter.",
			words = "Use a few more words, please.",
			today = "You already sent one today.",
			busy = "Sending...",
			error = "Could not send it. Try again in a moment.",
		}),
	}),
	-- Playing with friends (Phase 10): the HUD pill beside the potions.
	friends = table.freeze({
		pill = "Friend Boost",
	}),
	-- Rankings (Phase 10): the Tab list's columns (leaderstats).
	ranking = table.freeze({
		tabPower = "Power",
		tabRebirths = "Rebirths",
		-- The boards on the map (board 28), by id (Balance.rankings).
		titles = table.freeze({ power = "TOP POWER", rebirths = "TOP REBIRTHS", robux = "TOP ROBUX SPENT" }),
		you = "YOU",
		place = "#%d",
		outside = "%d+", -- below the top read
		robux = "R$ %s",
		footer = "Top %d - updates every %d min",
		empty = "No one yet: be the first!",
	}),
	-- The SHOP (Phase 9, decided 2026-12-16): no titles over its parts.
	shop = table.freeze({
		title = "SHOP",
		-- What each Game Pass does, by key.
		passes = table.freeze({
			powerX2 = "x2 Power on every click, forever",
			trophiesX2 = "x2 Trophies from every reward, forever",
			opAuto = "The fastest auto-clicker",
			autoHatch = "Opens eggs one after another",
			autoRebirth = "Rebirths by itself when it can",
			petSlot6 = "One more pet equipped",
			petSlot7 = "One more pet equipped",
			returnPad2x = "The Return Pad that pays 2x",
			returnPad10x = "The Return Pad that pays 10x",
		}),
		trail = "Exclusive trail - x%s Power",
		egg = "Exclusive pets - see the odds",
		-- "x2 Power for 10 min"
		potion = "x%s %s for %d min",
	}),
	-- Potions (Phase 8): their names and what they boost.
	potions = table.freeze({
		names = table.freeze({ power = "Power Potion", trophy = "Trophy Potion", luck = "Luck Potion" }),
		boosts = table.freeze({ power = "Power", trophy = "Trophies", luck = "Luck" }),
		-- "Luck Potion! x2 Luck +5:00"
		granted = "%s! x%s %s +%s",
	}),
	-- Trails (Phase 7).
	trails = table.freeze({
		title = "TRAILS",
		wornHint = "Worn: follows you everywhere",
		none = "No trail yet",
		bonus = "x%s Power  -  x%s Title Luck",
		buy = "BUY",
		equip = "EQUIP",
		equipped = "EQUIPPED",
		world = "WORLD %d",
		special = "SPECIAL",
		hint = "Each trail is a step up. Buy in any order: the one you buy is worn.",
		unlocked = "Unlocked trail: %s!",
		-- Chosen by the user (2026-12-14): World 1 keeps humble names.
		names = table.freeze({
			trail01 = "Wooden",
			trail02 = "Marble",
			trail03 = "Wind",
			trail04 = "Mysterious Green",
			trail05 = "Ember",
			special01 = "Prism",
			-- Exclusive, sold for Robux in the SHOP (decided 2026-12-16).
			royalVelvet = "Royal Velvet",
			goldenComet = "Golden Comet",
			auroraCrown = "Aurora Crown",
		}),
	}),
	-- Titles (Phase 7).
	titles = table.freeze({
		title = "TITLES",
		equippedHint = "Equipped: shown over your head",
		none = "No title yet",
		power = "x%s Power",
		luck = "Title Luck x%s  -  a title you already have is a wasted roll",
		roll = "ROLL",
		autoRoll = "Auto Roll",
		on = "ON",
		off = "OFF",
		collection = "Collection %d / %d",
		mine = "MY TITLES",
		catalog = "CATALOG",
		empty = "No titles yet: roll one!",
		hidden = "???",
		equipped = "EQUIPPED",
		rolledNew = "New! %s",
		rolledOld = "%s (already yours)",
		unlocked = "New best title: %s!",
		lucky = "%s got a %s title: %s!",
		-- Suggested by Claude and chosen by the user (2026-12-14); in shown
		-- order (CATALOGO.md).
		names = table.freeze({
			title01 = "Rookie",
			title02 = "NPC",
			title03 = "Clicker",
			title04 = "Speedster",
			title05 = "Button Masher",
			title06 = "Try Hard",
			title07 = "Grinder",
			title08 = "Snack Goblin",
			title09 = "Fast Fingers",
			title10 = "Main Character",
			title11 = "Sigma",
			title12 = "Aura Farmer",
			title13 = "Rizzler",
			title14 = "Big Brain",
			title15 = "Combo King",
			title16 = "Trophy Hunter",
			title17 = "Stage Crusher",
			title18 = "Brainrot Fan",
			title31 = "Lowkey Cracked",
			title32 = "Built Different",
			title19 = "Boss Slayer",
			title33 = "Absolute Cinema",
			title20 = "Pet Whisperer",
			title34 = "Trippi Tropper",
			title21 = "Mewing Master",
			title35 = "Lord of the Pads",
			title22 = "Ohio Survivor",
			title23 = "Chaos Maker",
			title24 = "Unstoppable",
			title25 = "Sahur Legend",
			title36 = "Certified Goat",
			title26 = "Crocodillo Pilot",
			title37 = "Patapim Prodigy",
			title27 = "Brainrot Royalty",
			title28 = "Infinite Aura",
			title29 = "Final Boss",
			title30 = "Charles's Best Friend",
		}),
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
		skip = "Skip to Stage %d", -- Skip Stage (Robux, Phase 9)
		-- Shown names of the worlds (the map's WorldId); others show the id.
		worlds = table.freeze({ World1 = "WORLD 1" }),
		-- Grey tabs after the real worlds, for worlds still to come (user,
		-- 2026-12-15); take a line out when that world exists.
		soon = table.freeze({ "WORLD 2 - COMING SOON" }),
	}),
	-- The "You Died!" screen.
	death = table.freeze({
		title = "YOU DIED!",
		stage = "Stage %d",
		enemiesLeft = "Stage %d  -  %d enemies left",
		returnButton = "RETURN",
		revive = "REVIVE",
		clear = "CLEAR THIS STAGE",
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
		autoOn = "ON", -- Auto Rebirth's chip once owned (Phase 9)
		autoOff = "OFF",
	}),
})
