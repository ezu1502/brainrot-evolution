--!strict
--[[
	The look of the interface: colours, font and outlines. PROVISIONAL style
	(the visual polish comes later); changing the look means editing this
	module, not the logic of each piece of the HUD.
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

export type BubbleStyle = { color: Color3, size: number, textSize: number, glow: Color3? }

-- Power bubbles by multiplier (sizes in pixels on the reference screen). A
-- multiplier added to Balance without a look here uses the smallest one.
local bubbleStyles: { [number]: BubbleStyle } = {
	-- Phase 11: about a fifth bigger (user, 2026-12-17).
	[2] = { color = hex("16A9E0"), size = 104, textSize = 34 },
	[3] = { color = hex("2FBF71"), size = 116, textSize = 38 },
	[5] = { color = hex("E5338C"), size = 132, textSize = 44 },
	[10] = { color = hex("FFC21C"), size = 156, textSize = 52, glow = hex("FFE04A") },
}

return table.freeze({
	font = Enum.Font.GothamBlack,
	fontBold = Enum.Font.GothamBold, -- small captions
	colors = table.freeze({
		ink = hex("2A2430"), -- the "meme outline" and dark panels
		white = hex("FFFFFF"),
		gold = hex("FFC21C"),
		cyan = hex("16A9E0"),
		magenta = hex("E5338C"),
		tomato = hex("E0472E"),
		green = hex("2FBF71"),
		orange = hex("FF8A2A"),
		cream = hex("F4EEE3"),
		paleGold = hex("FFE9A8"),
		palePink = hex("FFC9E3"),
		muted = hex("6B6275"), -- small captions on light panels
		disabled = hex("CFC8D6"), -- a button that cannot be used yet
		disabledText = hex("4A4352"),
		backdrop = hex("120E18"), -- behind an open panel
	}),
	-- Outline thickness of outlined text, by size.
	stroke = table.freeze({
		large = 4,
		small = 2.5,
		caption = 2,
	}),
	-- Dark panels (counters, chips, tabs): ink with this transparency.
	panelTransparency = 0.12,
	-- The darkened screen behind an open panel (0 = opaque).
	backdropTransparency = 0.38,
	-- The HUD is laid out for this screen size and scaled down on smaller ones.
	referenceSize = Vector2.new(1280, 720),
	-- Click feedback: sizes in pixels, times in seconds. Pools are reused, so
	-- feedback never creates objects while the player clicks.
	effects = table.freeze({
		gainTextSize = 34,
		gainRise = 70,
		gainDuration = 0.6,
		gainPool = 30,
		sparkSize = 9,
		sparksPerClick = 4,
		sparkDistance = 46,
		sparkDuration = 0.35,
		sparkPool = 64,
		-- Auto clicks look like hand clicks, at random spots of this part of the
		-- screen (fractions: left, top, right, bottom), clear of the HUD.
		autoArea = Rect.new(0.27, 0.27, 0.73, 0.62),
		autoSound = false, -- 20 clicks a second of sound gets tiring
		punchScale = 1.15,
		punchDuration = 0.12,
		-- The passive gain beside the Power hops at each of its ticks.
		ratePulse = 1.25,
		ratePulseDuration = 0.2,
		-- New Level: a short glow on the bar and a small hop of "Lvl. N". Kept
		-- discreet on purpose: with upgrades the Level goes up very often.
		levelUpGlow = 0.5,
		levelUpHop = 1.2,
		levelUpHopDuration = 0.18,
	}),
	-- Training Pads in the world: surface colours of the map's identity, the
	-- soft halo behind the Rebirth requirement, and the pulse and sparks of the
	-- pad the player is on.
	pads = table.freeze({
		unlockedSurface = hex("16A9E0"),
		lockedSurface = hex("8F877C"),
		unlockedGlow = hex("3DDC5A"),
		lockedGlow = hex("FF3B30"),
		-- The floating text, in studs: its box (top row: the BEST tag) and the
		-- height of its centre, so its lower line clears an avatar on the pad.
		textHeight = 9.2,
		textSize = Vector2.new(10.4, 4.3),
		-- The best unlocked pad stands out in gold.
		bestSurface = hex("FFC21C"),
		bestText = hex("FFD54A"),
		-- Overlapping texts: the one behind fades (see PadView.faded).
		-- Gentle on purpose: a text too faint reads as a pad turned off.
		fadeAmount = 0.45, -- 0 = opaque, 1 = invisible
		fadeSpeed = 3, -- how fast it changes, per second (about a second in all)
		fadeCheck = 0.1, -- seconds between overlap checks
		overlapToFade = 0.12, -- share of the smaller text covered
		-- The outline and glow keep their thickness in pixels, so they spill
		-- past the text: counted when looking for overlaps.
		overlapMargin = 6,
		overlapToStayFaded = 0.04,
		textMaxDistance = 140,
		pulseColor = hex("FFF1B8"),
		pulsePeriod = 1.4, -- seconds from the centre to the edges
		pulseRings = 2,
		sparkColor = hex("FFD54A"),
		-- The light of the pad the player stands on (Phase 11; studs).
		glowColor = hex("FFE08A"),
		glowRange = 16,
		glowBrightness = 2.5,
		sparkRate = 9,
	}),
	bubbles = table.freeze({
		styles = bubbleStyles,
		-- Where they appear (screen fractions): two bands beside the character,
		-- clear of the HUD and of the pad's floating text.
		zones = table.freeze({ Rect.new(0.25, 0.24, 0.39, 0.62), Rect.new(0.61, 0.24, 0.75, 0.62) }),
		minScale = 0.7, -- small screens shrink them no further: still easy to tap
		transparency = 0.16,
		floatHeight = 6,
		floatSpeed = 2.2,
		blinkFrom = 1.5, -- seconds left when they start blinking
		blinkPeriod = 0.3,
		popDuration = 0.4,
		popSparks = 8,
		gainTextSize = 48,
		gainRise = 60,
		gainDuration = 0.9,
		-- Phase 11: the soap look, the jelly wobble and the cute pop.
		rimTransparency = 0.45,
		-- The soft shadow under each bubble (pixels down and right) and the
		-- darker bottom that makes it round.
		shadowOffset = Vector2.new(6, 10),
		shadowTransparency = 0.72,
		shadeTransparency = 0.55,
		wobble = 0.035, -- share of the size it stretches each way
		wobbleSpeed = 3.1,
		appearFrom = 0.35, -- pops in from this scale
		appearDuration = 0.35,
		vanishDuration = 0.25,
		stretchDuration = 0.12,
		flashDuration = 0.22,
		popDrops = 10,
		dropDuration = 0.7,
		dropFall = 70, -- pixels the drops fall
		gainJumpDuration = 0.3,
	}),
	-- Fighting: the provisional enemies (shapes until the Brainrots come),
	-- their health bars, the damage numbers and the strike ring. Sizes in
	-- studs unless said otherwise, times in seconds.
	combat = table.freeze({
		meleeColor = hex("E0472E"),
		shooterColor = hex("8E5BD9"),
		eyeColor = hex("FFFFFF"),
		enemySize = 4,
		-- The map's enemy spawns are this high above the floor.
		spawnHeight = 3,
		barSize = Vector2.new(5, 0.7),
		barFill = hex("FF4D4D"),
		barMaxDistance = 140,
		hitFlash = hex("FFFFFF"),
		hitFlashDuration = 0.12,
		defeatDuration = 0.25,
		damageLight = hex("FFFFFF"),
		damageHeavy = hex("FF8A2A"),
		damageSize = Vector2.new(4, 1.6),
		damageHeavyScale = 1.4,
		damageRise = 3,
		damageDuration = 0.8,
		lightRing = hex("FFFFFF"),
		heavyRing = hex("FF8A2A"),
		ringDuration = 0.22,
		ringTransparency = 0.35,
		-- The HUD pieces, in pixels on the reference screen.
		lightButton = 60,
		heavyButton = 72,
		cooldownShade = 0.28, -- transparency of the dark sweep while waiting
		pipSize = 14,
		pipAlive = hex("FF4D4D"),
		pipDefeated = hex("5A5266"),
		-- The player's health bar (pixels) and what shows a hit on them.
		healthBarSize = Vector2.new(400, 36),
		healthFill = hex("2FBF71"),
		healthLow = hex("FF4D4D"), -- the fill below lowFraction
		lowFraction = 0.3,
		regenGlow = hex("2FBF71"),
		hurtNumber = hex("FF4D4D"),
		hurtFlash = hex("E0472E"),
		hurtFlashTransparency = 0.7, -- at the strongest moment
		hurtFlashDuration = 0.35,
		-- Enemies in motion and their attacks (studs, seconds).
		followSpeed = 14, -- how fast a drawn enemy catches up with the server
		windupColor = hex("FFE04A"),
		windupGrow = 1.25,
		projectileColor = hex("C79BFF"),
		projectileSize = 1.4,
		-- The boss: its shape, the slam's circle and the HUD's boss bar.
		bossScale = 3,
		bossColor = hex("B0263F"),
		slamColor = hex("E0472E"),
		slamTransparency = 0.45,
		bossBarSize = Vector2.new(560, 40),
		bossBarFill = hex("FF4D4D"),
		bossBarOutline = hex("FFC21C"),
		-- The "You Died!" card (pixels).
		deathWidth = 520,
		deathBackdrop = 0.45,
	}),
	-- The run: the locked exit of a room (a local barrier only this player
	-- meets), the reward over each Return Pad, and the banners (stage clear,
	-- Trophies collected). Studs for world pieces, pixels and seconds for the
	-- banners.
	journey = table.freeze({
		gateColor = hex("E0472E"),
		gateTransparency = 0.45,
		-- Phase 11: the closed exit glows and has an outline, to read at once.
		gateMaterial = Enum.Material.Neon,
		gateOutline = hex("FFE9A8"),
		gateOutlineThickness = 0.15,
		gateGlowRange = 12,
		gateGlowBrightness = 1.5,
		-- The floating "STAGE N / Recommended Power" over each room's door
		-- (studs; seen from up to doorTextMaxDistance).
		doorTextSize = Vector2.new(16, 5.5),
		-- From the hidden sign (over the door) down to the middle of the
		-- doorway (user, 2026-12-17: centred, not at the top).
		doorTextOffset = Vector3.new(0, -11, 0),
		doorTextMaxDistance = 140,
		doorStageColor = hex("FFC21C"),
		doorPowerColor = hex("FFFFFF"),
		padTextHeight = 7, -- above the pad's zone centre (about 11 studs up)
		padTextSize = Vector2.new(7, 2.4),
		padReward = hex("FFC21C"),
		padLocked = hex("CFC8DA"),
		padTextMaxDistance = 90,
		bannerTop = 150, -- from the top, under the Stage panel
		clearTitleSize = 44,
		clearDuration = 3.5,
		trophiesTitleSize = 72,
		trophiesDuration = 3,
		bannerPop = 0.18,
	}),
	-- The Upgrades panel (canvas board 18; pixels). `items` gives each Upgrade
	-- its round icon; one with no entry uses `defaultItem`.
	upgrades = table.freeze({
		width = 740,
		header = hex("16A9E0"),
		rowHeight = 62,
		rowGap = 8,
		visibleRows = 6, -- more rows scroll
		buttonSize = Vector2.new(130, 46),
		buy = hex("FFC21C"),
		levelChip = hex("2A2430"),
		levelText = hex("FFE9A8"),
		nextValue = hex("2FBF71"),
		defaultItem = table.freeze({ emoji = "⭐", color = hex("8A8494") }),
		items = table.freeze({
			damage = table.freeze({ emoji = "⚔️", color = hex("E0472E") }),
			attackSpeed = table.freeze({ emoji = "⚡", color = hex("FF8A2A") }),
			maxHealth = table.freeze({ emoji = "❤️", color = hex("2FBF71") }),
			moveSpeed = table.freeze({ emoji = "👟", color = hex("16A9E0") }),
			trophyBonus = table.freeze({ emoji = "🏆", color = hex("FFC21C") }),
			petSlots = table.freeze({ emoji = "🐾", color = hex("2FBF71") }),
			petLuck = table.freeze({ emoji = "🍀", color = hex("7B2FFF") }),
			titleLuck = table.freeze({ emoji = "👑", color = hex("FFB400") }),
			globalMultiplier = table.freeze({ emoji = "🌐", color = hex("E5338C") }),
		}),
	}),
	-- The Brainrot podiums (canvas board 19): the panel over each podium, in
	-- studs (it lives in the world), and its chips.
	brainrots = table.freeze({
		panelSize = Vector2.new(9, 3.6),
		panelHeight = 10, -- above the Display anchor (over the figure)
		panelMaxDistance = 80,
		baseText = hex("FFE9A8"),
		equipped = hex("2FBF71"),
		owned = hex("2A2430"),
		ownedText = hex("FFE9A8"),
		-- Not gold: the Trophy icon on the price would disappear on it (user,
		-- 11/12/2026).
		buy = hex("16A9E0"),
		poor = hex("CFC8D6"),
		poorText = hex("4A4352"),
		figureLocked = hex("CFC8D6"),
	}),
	-- Rarity colours (Phase 7: pets, titles, trails). Secret also shimmers.
	rarities = table.freeze({
		common = hex("9A9AA6"),
		rare = hex("3D8BFF"),
		epic = hex("A64DFF"),
		legendary = hex("FFB400"),
		mythic = hex("FF3D7F"),
		secret = hex("111111"),
	}),
	-- Pets (canvas boards 20 and 21; pixels unless said).
	pets = table.freeze({
		header = hex("2FBF71"),
		width = 1000,
		tileSize = Vector2.new(96, 112),
		gridColumns = 6,
		gridHeight = 380,
		detailWidth = 210,
		equipBest = hex("16A9E0"),
		equip = hex("2FBF71"),
		unequip = hex("8A8494"),
		sell = hex("E0472E"),
		fuser = hex("7B2FFF"),
		fuserReach = 14, -- studs: the Fuser panel opens within this
		eggReach = 14, -- studs: the egg card shows within this
		eggCardWidth = 300,
		eggCardHeight = 176,
		-- The coloured band on top of each egg's card (like the panels'
		-- headers), by egg; others use the first.
		eggHeaders = table.freeze({ hex("16A9E0"), hex("FFB400"), hex("E5338C"), hex("8B3FD9"), hex("2EC4B6") }),
		-- The paid eggs' card (Phase 9, board 27): taller, one row per pet.
		paidCardWidth = 300,
		paidRowHeight = 22,
		paidOpen = hex("2FBF71"),
		-- The paid egg's card opened from the SHOP: over the panels (50),
		-- and bigger, as it is not over a stand.
		paidScreenOrder = 60,
		paidScreenScale = 1.4,
		hidden = hex("CFC8D6"),
		revealDuration = 2.5,
		-- The egg opening (seconds and degrees): it wobbles faster and
		-- faster, then pops. Bigger for Mythic and Secret; short with Auto
		-- Hatch.
		hatchWobbles = 6,
		hatchDuration = 1,
		hatchQuick = 0.45,
		hatchAngle = 14,
		hatchAngleBig = 26,
		hatchBigDuration = 1.6,
		eggSize = Vector2.new(150, 190),
		follower = 1.6, -- studs: a following pet's size
		followerGap = 3,
		announceDuration = 4,
	}),
	-- Titles (canvas board 22; pixels unless said).
	titles = table.freeze({
		header = hex("FFB400"),
		width = 960,
		columns = 5,
		tileHeight = 58,
		gridHeight = 300,
		roll = hex("FFC21C"),
		rollOff = hex("CFC8D6"), -- ROLL without the Trophies
		autoRoll = hex("16A9E0"),
		tabOn = hex("16A9E0"),
		tabOff = hex("8A8494"),
		locked = hex("E6E0EA"), -- a title not had yet, in the catalog
		lockedBorder = hex("B8B0C0"),
		equipped = hex("2FBF71"),
		-- Over the head (studs and pixels): above the name.
		tagOffset = 3.4,
		tagSize = Vector2.new(260, 40),
		tagTextSize = 22,
		tagBigTextSize = 28, -- Legendary and above
		tagDistance = 90,
	}),
	-- The REWARDS panel (canvas board 23; pixels).
	rewards = table.freeze({
		header = hex("FFC21C"),
		width = 960,
		daySize = Vector2.new(104, 150),
		bigDayWidth = 200, -- the last day of the cycle
		today = hex("FFF4CC"),
		claimedTransparency = 0.5,
		rowHeight = 60,
		claim = hex("2FBF71"),
		claimOff = hex("CFC8D6"),
		-- The bar of each playtime timer, by id; others use the first.
		bars = table.freeze({ every5 = hex("2FBF71"), every15 = hex("16A9E0"), every60 = hex("E5338C") }),
		trophyIcon = "🏆",
		-- The red count on a HUD button with rewards waiting (board 25).
		alert = hex("E0472E"),
	}),
	-- The QUESTS panel (canvas board 24; pixels).
	quests = table.freeze({
		header = hex("16A9E0"),
		width = 880,
		rowHeight = 78,
		listHeight = 360, -- four rows; more scroll
		tabOn = hex("16A9E0"),
		tabOff = hex("8A8494"),
		bar = hex("16A9E0"),
		barDone = hex("2FBF71"),
		-- PROVISIONAL emoji, by counter or stat; others use `fallback`.
		icons = table.freeze({
			enemies = "⚔️",
			stages = "🚩",
			bosses = "👹",
			padRewards = "🏆",
			eggs = "🥚",
			titleRolls = "👑",
			clicks = "👆",
			fusions = "🌀",
			playtime = "⏰",
			rebirths = "🔄",
			highestStage = "🚩",
			brainrots = "🧠",
			pets = "🐾",
			titles = "👑",
			trails = "✨",
			upgradeLevels = "📈",
		}),
		fallback = "⭐",
	}),
	-- The SETTINGS panel (note n14; pixels).
	settings = table.freeze({
		header = hex("8A8494"),
		width = 640,
		on = hex("2FBF71"),
		off = hex("8A8494"),
		redeem = hex("16A9E0"),
		good = hex("2FBF71"),
		bad = hex("E0472E"),
	}),
	-- Potions on the HUD (canvas board 25; pixels unless said).
	potions = table.freeze({
		-- friends: the Friends pill (Phase 10), shown with the potions.
		colors = table.freeze({ power = hex("FF8A2A"), trophy = hex("FFC21C"), luck = hex("2FBF71"), friends = hex("16A9E0") }),
		-- PROVISIONAL emoji, like the HUD's other icons.
		icons = table.freeze({ power = "⚡", trophy = "🏆", luck = "🍀", friends = "👥" }),
		height = 44,
		gap = 8,
		toastTop = 150, -- the "Luck Potion! ..." notice, from the top
		toastDuration = 2.5,
	}),
	-- The FEEDBACK window (Phase 10, canvas board 29; pixels).
	feedback = table.freeze({
		header = hex("16A9E0"),
		width = 560,
		boxHeight = 150,
		send = hex("2FBF71"),
		sendOff = hex("CFC8D6"),
		band = hex("E9DFC9"), -- behind the reward line
		problem = hex("E0472E"), -- an answer that is not "ok"
		promptDistance = 12, -- studs: the totem's E button
	}),
	-- The ranking boards on the map (Phase 10, canvas board 28): drawn on
	-- each TV's screen (a landscape SurfaceGui; pixels at pixelsPerStud).
	ranking = table.freeze({
		pixelsPerStud = 60,
		maxDistance = 220, -- studs: farther, the board is not drawn
		headers = table.freeze({ power = hex("FF8A2A"), rebirths = hex("E5338C"), robux = hex("2FBF71") }),
		headerHeight = 66,
		rowHeight = 38,
		rowGap = 5,
		youHeight = 46,
		medals = table.freeze({ hex("FFC21C"), hex("C9CED6"), hex("D98C4A") }), -- 1st, 2nd, 3rd
		medalRows = table.freeze({ hex("FFF4CC"), hex("F1F3F6"), hex("FBE7D6") }),
		rowLine = hex("E3DACB"),
		mine = hex("FFF1A8"), -- the player's own row
	}),
	-- The Brainrots alive on their podiums (Phase 11; studs, radians,
	-- cycles per second).
	brainrotIdle = table.freeze({
		maxDistance = 120, -- farther, they stand still (saves work)
		speed = 1.6,
		bob = 0.12,
		sway = 0.035,
		armSwing = 0.22,
		legLift = 0.18,
		tailFlutter = 0.35,
	}),
	-- The SHOP (Phase 9, canvas board 26; pixels). On top, with no title, the
	-- Robux part (Game Passes, exclusive trails, paid eggs) in a list that
	-- scrolls; under it, on a darker band, the Trophy part (potions).
	shop = table.freeze({
		header = hex("E0472E"),
		width = 1040,
		robuxHeight = 330, -- the Robux list's visible height (it scrolls)
		cardSize = Vector2.new(182, 150),
		cardGap = 14,
		iconSize = 52,
		buy = hex("2FBF71"),
		owned = hex("8A8494"),
		ownedTransparency = 0.3, -- an owned card, faded
		trophyBand = hex("E9DFC9"), -- behind the Trophy part
		trophyCard = hex("FFFDF6"),
		trophyHeight = 100,
		trophyBuy = hex("FFC21C"),
		trophyBuyOff = hex("CFC8D6"), -- not enough Trophies
		-- The Game Passes' icons (PROVISIONAL emoji, like the HUD's) and
		-- circle colours, by key.
		icons = table.freeze({
			powerX2 = "💪",
			trophiesX2 = "🏆",
			opAuto = "⚡",
			autoHatch = "🥚",
			autoRebirth = "🔁",
			petSlot6 = "🐾",
			petSlot7 = "🐾",
			returnPad2x = "💰",
			returnPad10x = "💎",
		}),
		iconColors = table.freeze({
			powerX2 = hex("FF8A2A"),
			trophiesX2 = hex("FFC21C"),
			opAuto = hex("FFC21C"),
			autoHatch = hex("2FBF71"),
			autoRebirth = hex("A64DFF"),
			petSlot6 = hex("E5338C"),
			petSlot7 = hex("E5338C"),
			returnPad2x = hex("16A9E0"),
			returnPad10x = hex("16A9E0"),
		}),
		eggIcon = "🥚",
	}),
	-- Trails (pixels unless said; no board: like the other panels).
	trails = table.freeze({
		header = hex("FF8A2A"),
		width = 760,
		cardHeight = 76,
		listHeight = 380,
		buy = hex("16A9E0"),
		buyOff = hex("CFC8D6"), -- BUY without the Trophies
		equip = hex("2FBF71"),
		equipped = hex("8A8494"),
		-- Each trail's colours (start, end), by id, matching its name
		-- (2026-12-14); others use `fallback`.
		colors = table.freeze({
			trail01 = table.freeze({ hex("8B5A2B"), hex("C8955A") }), -- Wooden
			trail02 = table.freeze({ hex("F4F4F4"), hex("9A9AA6") }), -- Marble
			trail03 = table.freeze({ hex("FFFFFF"), hex("9FD8FF") }), -- Wind
			trail04 = table.freeze({ hex("0B6B3A"), hex("39FF88") }), -- Mysterious Green
			trail05 = table.freeze({ hex("FF8A2A"), hex("E0472E") }), -- Ember
			special01 = table.freeze({ hex("FF3D7F"), hex("FFB400") }), -- Prism (rainbow)
			royalVelvet = table.freeze({ hex("6A0DAD"), hex("E5338C") }), -- Royal Velvet
			goldenComet = table.freeze({ hex("FFF1A8"), hex("FFB400") }), -- Golden Comet
			auroraCrown = table.freeze({ hex("39FF88"), hex("A64DFF") }), -- Aurora Crown
		}),
		fallback = table.freeze({ hex("FFFFFF"), hex("CFC8D6") }),
		rainbow = table.freeze({ special01 = true }), -- drawn in many colours
		-- The ribbon behind the character (studs and seconds).
		height = 1.6, -- between its two edges, centred on the body
		lifetime = 0.6,
		lightEmission = 0.4,
	}),
	-- The TELEPORT panel (pixels): a first version, to be polished.
	teleport = table.freeze({
		width = 780,
		tileSize = Vector2.new(126, 104),
		gap = 12,
		gridHeight = 250, -- two rows; more scroll
		tileOpen = hex("FFFFFF"),
		tileLocked = hex("CFC8D6"),
		tabIdle = hex("8A8494"),
		tabSoon = hex("CFC8D6"), -- a world still to come: no action
		soonWidth = 260,
		trophyText = hex("B8860B"),
		bossBadge = hex("B0263F"),
	}),
	-- PROVISIONAL sounds: rbxasset paths ship with every Roblox client. Swap the
	-- ids for the final sounds; an empty id plays nothing.
	sounds = table.freeze({
		click = table.freeze({ id = "rbxasset://sounds/volume_slider.ogg", volume = 0.35, minInterval = 0.05 }),
		bubblePop = table.freeze({ id = "rbxasset://sounds/volume_slider.ogg", volume = 0.7, speed = 1.8 }),
	}),
})
