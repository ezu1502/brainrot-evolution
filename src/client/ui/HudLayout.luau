--!strict
--[[
	WHAT the HUD shows and WHERE. Data only: moving a region, adding, removing,
	recolouring or renaming a button is an edit here. How each kind of element
	looks is in Widgets; colours and fonts in Theme; displayed names in
	Shared.content.Labels.

	Sizes are pixels on the reference screen (Theme.referenceSize); smaller
	screens scale the whole HUD down. Every `id` is how a feature finds its
	button later (Hud.button(id)) and must be unique.

	Icons are PROVISIONAL emoji; replace one with { image = "rbxassetid://..." }.
	Texts in [brackets] are placeholders for values that do not exist yet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Products = require(ReplicatedStorage.Shared.config.Products)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

export type Item = {
	id: string,
	text: string,
	color: Color3,
	icon: Widgets.Icon?,
	captionColor: Color3?, -- counters
	value: string?, -- counters: the starting value
	badge: string?, -- tiles: a corner badge
	chip: Widgets.Chip?, -- side buttons
	height: number?, -- the wide menu button
}

local C = Theme.colors
local T = Labels.hud

-- Top left: counters on dark pills.
local counters: { Item } = {
	{ id = "rebirths", text = T.rebirths, value = "0", color = C.magenta, captionColor = C.palePink, icon = { emoji = "🔄" } },
	{ id = "trophies", text = T.trophies, value = "0", color = C.gold, captionColor = C.paleGold, icon = { emoji = "🏆" } },
}

-- Top right: small tiles.
local corner: { Item } = {
	{ id = "rewards", text = T.rewards, color = C.gold, icon = { emoji = "🎁" } },
	{ id = "quests", text = T.quests, color = C.cyan, icon = { emoji = "📜" } },
	{ id = "settings", text = T.settings, color = C.cream, icon = { emoji = "⚙️" } },
}

-- Left side, vertically centred: the menus, filled row by row.
local menu: { Item } = {
	{ id = "upgrades", text = T.upgrades, color = C.cyan, icon = { emoji = "📈" } },
	{ id = "titles", text = T.titles, color = C.gold, icon = { emoji = "👑" } },
	{ id = "rebirth", text = T.rebirth, color = C.magenta, icon = { emoji = "🔄" }, badge = "[%]" },
	{ id = "pets", text = T.pets, color = C.green, icon = { emoji = "🐾" } },
	{ id = "trails", text = T.trails, color = C.orange, icon = { emoji = "✨" } },
	{ id = "shop", text = T.shop, color = C.tomato, icon = { emoji = "🛒" } },
}

-- Under the Level bar: Power purchases.
local purchases: { Item } = {
	{ id = "buy1", text = "+[QTD] Power", color = C.cyan },
	{ id = "buy2", text = "+[QTD] Power", color = C.magenta },
	{ id = "buy3", text = "+[QTD] Power", color = C.gold },
}

-- Right of the bottom block, as tall as the bar and the purchases.
local side: { Item } = {
	{ id = "opAuto", text = T.opAuto, color = C.gold, icon = { emoji = "⚡" }, chip = { text = string.format(Labels.store.price, Products.passes.opAuto.price), color = C.paleGold } },
	{ id = "autoClick", text = T.autoClick, color = C.cyan, icon = { emoji = "👆" }, chip = { text = T.off, color = C.white, width = 52 } },
}

return table.freeze({
	margin = 24, -- from the left and right edges
	top = 20, -- from the top (below Roblox's top bar)
	bottom = 12, -- from the bottom edge
	-- The Stage panel and boss bar start this far below `top` (where the
	-- TELEPORT button was until 2026-12-12; kept so they did not move).
	stageTop = 56,

	counters = table.freeze({ gap = 12, items = counters }),
	-- Under the counters: one pill per active potion (Phase 8, board 25).
	potionsTop = 94,
	corner = table.freeze({ tileSize = 84, gap = 12, items = corner }),
	menu = table.freeze({
		tileSize = 96,
		columns = 2,
		gap = 12,
		items = menu,
		collapseTab = Vector2.new(26, 48),
		-- TELEPORT (was STAGES): a wide button under the menus, as wide as
		-- the grid (moved from the top of the screen on 2026-12-12 so the top
		-- stays free; it hid the egg cards). Hidden on a run.
		wide = table.freeze({ id = "teleport", text = T.teleport, color = C.tomato, icon = { emoji = "🌀" }, height = 56 }) :: Item,
	}),
	center = table.freeze({
		width = 640,
		gap = 8,
		-- Top to bottom. "power" and "levelBar" are PowerHud's, the rest the shell's.
		-- "health" is CombatHud's and shows only inside a Stage.
		slots = table.freeze({ "health", "multiplier", "power", "levelBar", "purchases" }),
		multiplier = table.freeze({ id = "multiplier", value = "x1" }),
		purchases = table.freeze({ height = 48, gap = 16, items = purchases }),
	}),
	side = table.freeze({ width = 220, height = 48, gap = 4, offset = 16, items = side }),
	-- Shown only inside a Stage: the Stage panel under STAGES (one pip per
	-- enemy) and the two strike buttons over the side block.
	combat = table.freeze({
		stagePanel = table.freeze({ size = Vector2.new(300, 50), gap = 10 }),
		strikes = table.freeze({ gap = 16, above = 8 }),
		bossBar = table.freeze({ gap = 10 }), -- under the Stage panel
	}),
})
