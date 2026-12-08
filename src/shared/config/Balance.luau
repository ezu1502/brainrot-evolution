--!strict
--[[
	Every balancing number of the game, and nothing else: no logic lives here.
	Modules read their values from this table instead of repeating them.

	PROVISIONAL. These values are a first hypothesis to be revised with
	empirical play data. In particular, the exponential level curve is not a
	permanent rule of the game: later Rebirths do not have to take
	exponentially longer (see the specification, section 21).

	The Level is only a reading of the Power: reaching a Level never spends
	or changes Power.

	progression
	  curve       kind of curve, implemented in Shared.rules.Curves
	  startLevel  the Level of a player with 0 Power (also after a Rebirth)
	  base        Power to go from startLevel to the next Level
	  growth      each Level costs this many times the previous one
	  Reference pace: 6 clicks per second at +1 Power per click reaches the
	  first Rebirth (Level 5, 439 Power) in about 1 min 13 s of active clicking.

	rebirth
	  levelsPerRebirth  the n-th Rebirth needs Level levelsPerRebirth * n
	                    (5, 10, 15...); one Rebirth at a time, extra Levels
	                    are lost
	  multiplier.k      Power multiplier after n Rebirths: M(n) = (n + 1)^k.
	                    k = 1 gives x1, x2, x3...; a k slightly above 1 makes
	                    each Rebirth a little better than the last. A Super
	                    Rebirth (later) will turn it into (n + m)^k, every
	                    Super Rebirth raising m (today m = 1)

	trainingPads  one row per Training Pad, in order (row 1 is TrainingPad_01,
	              Index 1 in the map): the Rebirths that unlock it and the
	              multiplier of a click made while standing on it. Both must
	              grow from row to row. A 13th pad is a new row plus a pad in
	              the map.

	padPassive
	  perSecond     clicks per second a Training Pad makes by itself while the
	                player stands on it (worth a click on that pad; adds to
	                hand clicks and auto-clickers)

	bubbles       Power bubbles on Training Pads (Shared.rules.Bubbles)
	  rollInterval    seconds between rolls
	  maxOnScreen     bubbles at once
	  lifetime        seconds a bubble stays
	  guaranteeAfter  at least one bubble every this many seconds on pads
	  types           multiplier (in clicks), chance of appearing at each
	                  roll, and weight in the guaranteed bubble's draw

	autoClick
	  free.perSecond  clicks per second of the free auto-clicker
	  op.perSecond    clicks per second of the OP auto-clicker (paid later)
	  Both add to the player's own clicks; only one runs at a time; each is
	  OFF whenever the player joins.

	click
	  power       Power gained per click, before any multiplier
	  rate        limit on Click messages per player, as a token bucket: up to
	              `burst` clicks at once, refilled at `perSecond`. A click over
	              the limit is dropped silently: no queue, no later credit.
]]

return table.freeze({
	progression = table.freeze({
		curve = "exponential",
		startLevel = 0,
		base = 65,
		growth = 1.15,
	}),
	rebirth = table.freeze({
		levelsPerRebirth = 5,
		multiplier = table.freeze({ k = 1 }),
	}),
	trainingPads = table.freeze({
		table.freeze({ rebirths = 2, multiplier = 3 }), -- 01
		table.freeze({ rebirths = 5, multiplier = 6 }), -- 02
		table.freeze({ rebirths = 10, multiplier = 15 }), -- 03
		table.freeze({ rebirths = 20, multiplier = 40 }), -- 04
		table.freeze({ rebirths = 35, multiplier = 120 }), -- 05
		table.freeze({ rebirths = 50, multiplier = 400 }), -- 06
		table.freeze({ rebirths = 75, multiplier = 1500 }), -- 07
		table.freeze({ rebirths = 100, multiplier = 6000 }), -- 08
		table.freeze({ rebirths = 150, multiplier = 25000 }), -- 09
		table.freeze({ rebirths = 250, multiplier = 100000 }), -- 10
		table.freeze({ rebirths = 350, multiplier = 350000 }), -- 11
		table.freeze({ rebirths = 500, multiplier = 1000000 }), -- 12
	}),
	padPassive = table.freeze({ perSecond = 3 }),
	bubbles = table.freeze({
		rollInterval = 1,
		maxOnScreen = 3,
		lifetime = 5.5,
		guaranteeAfter = 10,
		types = table.freeze({
			table.freeze({ multiplier = 2, chance = 0.10, weight = 10 }),
			table.freeze({ multiplier = 3, chance = 0.05, weight = 5 }),
			table.freeze({ multiplier = 5, chance = 0.025, weight = 2.5 }),
			table.freeze({ multiplier = 10, chance = 0.01, weight = 1 }),
		}),
	}),
	autoClick = table.freeze({
		free = table.freeze({ perSecond = 4 }),
		op = table.freeze({ perSecond = 20 }),
	}),
	click = table.freeze({
		power = 1,
		rate = table.freeze({ perSecond = 20, burst = 25 }),
	}),
})
