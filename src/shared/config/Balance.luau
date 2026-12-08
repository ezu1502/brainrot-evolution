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
	autoClick = table.freeze({
		free = table.freeze({ perSecond = 3 }),
		op = table.freeze({ perSecond = 20 }),
	}),
	click = table.freeze({
		power = 1,
		rate = table.freeze({ perSecond = 20, burst = 25 }),
	}),
})
