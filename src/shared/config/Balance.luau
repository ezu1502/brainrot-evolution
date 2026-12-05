--!strict
--[[
	Every balancing number of the game, and nothing else: no logic lives here.
	Modules read their values from this table instead of repeating them.

	PROVISIONAL. These values are a first hypothesis to be revised with
	empirical play data. In particular, the exponential level curve is not a
	permanent rule of the game: later Rebirths do not have to take
	exponentially longer (see the specification, section 21).

	progression
	  curve       kind of curve, implemented in Shared.rules.Curves
	  startLevel  the Level of a player with 0 Power (also after a Rebirth)
	  base        Power to go from startLevel to the next Level
	  growth      each Level costs this many times the previous one
	  Reference pace: 6 clicks per second at +1 Power per click reaches the
	  first Rebirth (Level 5) in about 1 min 24 s of active clicking.
]]

return table.freeze({
	progression = table.freeze({
		curve = "exponential",
		startLevel = 0,
		base = 75,
		growth = 1.15,
	}),
})
