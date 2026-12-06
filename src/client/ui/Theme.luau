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
	colors = table.freeze({
		ink = hex("2A2430"), -- the "meme outline" and dark panels
		white = hex("FFFFFF"),
		gold = hex("FFC21C"),
		cyan = hex("16A9E0"),
		magenta = hex("E5338C"),
		tomato = hex("E0472E"),
	}),
	-- Outline thickness of outlined text, by size.
	stroke = table.freeze({
		large = 4,
		small = 2.5,
	}),
	-- The HUD is laid out for this screen size and scaled down on smaller ones.
	referenceSize = Vector2.new(1280, 720),
})
