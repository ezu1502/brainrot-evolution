--!strict
--[[
	How each Brainrot looks until its 3D model exists (Phase 6): one colour,
	worn by the player who equips it (body colours, set by the server so
	everyone sees it) and by its podium's figure once owned. Shared because
	both sides use it. A Brainrot with no entry uses DEFAULT.
]]

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

return table.freeze({
	DEFAULT = hex("8A8494"),
	colors = table.freeze({
		brainrot01 = hex("2FBF71"),
		brainrot02 = hex("16A9E0"),
		brainrot03 = hex("FF8A2A"),
		brainrot04 = hex("E5338C"),
		brainrot05 = hex("8A5CF6"),
		brainrot06 = hex("FFC21C"),
		brainrot07 = hex("E0472E"),
		brainrot08 = hex("00C2B8"),
		brainrot09 = hex("C7F25A"),
		brainrot10 = hex("FF5FA2"),
		brainrot11 = hex("3D5AFE"),
		brainrot12 = hex("FF7043"),
		brainrot13 = hex("B388FF"),
		brainrot14 = hex("FFD600"),
		brainrot15 = hex("FF1744"),
	}),
})
