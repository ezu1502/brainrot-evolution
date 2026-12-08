--!strict
--[[
	The look of the interface: colours, font and outlines. PROVISIONAL style
	(the visual polish comes later); changing the look means editing this
	module, not the logic of each piece of the HUD.
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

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
		textHeight = 8.5, -- studs above the pad: clear of an avatar standing on it
		textSize = Vector2.new(9, 3), -- studs
		textMaxDistance = 140,
		pulseColor = hex("FFF1B8"),
		pulsePeriod = 1.4, -- seconds from the centre to the edges
		pulseRings = 2,
		sparkColor = hex("FFD54A"),
		sparkRate = 9,
	}),
	-- PROVISIONAL sounds: rbxasset paths ship with every Roblox client. Swap the
	-- ids for the final sounds; an empty id plays nothing.
	sounds = table.freeze({
		click = table.freeze({ id = "rbxasset://sounds/volume_slider.ogg", volume = 0.35, minInterval = 0.05 }),
	}),
})
