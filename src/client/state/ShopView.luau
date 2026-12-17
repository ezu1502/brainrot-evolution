--!strict
--[[
	What the SHOP panel shows (Phase 9, board 26), from the player's data.
	Pure, so it is tested without a screen.

	  ShopView.screen(data, owns, paidAllowed) -> Screen
	      owns         (key) -> boolean: a Game Pass the server says the
	                   player has (Store.owns)
	      paidAllowed  whether this player may buy paid random items
	                   (PolicyService): if not, the paid eggs are left out

	The Robux part: the Game Passes (Products.shelf), the exclusive trails
	(Balance.trails with a pass) and the paid eggs, in that order. The
	Trophy part: the potions of Balance.shop, priced from the best Stage.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Products = require(ReplicatedStorage.Shared.config.Products)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Potions = require(ReplicatedStorage.Shared.rules.Potions)
local Shop = require(ReplicatedStorage.Shared.rules.Shop)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Trails = require(ReplicatedStorage.Shared.rules.Trails)

export type Card = {
	kind: string, -- "pass", "trail" or "egg"
	key: string, -- the Game Pass (pass, trail) or the egg id
	name: string,
	text: string,
	price: string, -- "R$ 299"
	owned: boolean,
	trail: string?, -- a trail's id (its colours)
	index: number?, -- an egg's stand index
}

export type PotionCard = {
	kind: string,
	name: string,
	text: string,
	price: string, -- Trophies, short ("1.2K")
	affordable: boolean,
}

export type Screen = {
	cards: { Card },
	potions: { PotionCard },
}

local ShopView = {}

local function priceText(key: string): string
	local row = (Products.passes :: any)[key] or (Products.products :: any)[key]
	return if row then string.format(Labels.store.price, row.price) else "?"
end

local function factorText(factor: number): string
	return if factor % 1 == 0 then tostring(factor) else string.format("%.1f", factor)
end

function ShopView.screen(data: any, owns: (key: string) -> boolean, paidAllowed: boolean): Screen
	local cards: { Card } = {}
	for _, key in Products.shelf do
		local row = (Products.passes :: any)[key]
		if row then
			table.insert(cards, {
				kind = "pass",
				key = key,
				name = row.name,
				text = (Labels.shop.passes :: { [string]: string })[key] or "",
				price = priceText(key),
				owned = owns(key),
			})
		end
	end
	for _, id in Trails.default.paidTrails() do
		local pass = Trails.default.passOf(id) :: string
		table.insert(cards, {
			kind = "trail",
			key = pass,
			name = (Labels.trails.names :: { [string]: string })[id] or id,
			text = string.format(Labels.shop.trail, factorText(Trails.default.multiplierOf(id))),
			price = priceText(pass),
			owned = owns(pass) or (data ~= nil and Stats.ownsTrail(data, id)),
			trail = id,
		})
	end
	if paidAllowed then
		for index = 1, Pets.default.eggCount() do
			local egg = Pets.default.eggAt(index) :: string
			local products = Pets.default.eggProducts(egg)
			if #products > 0 then
				table.insert(cards, {
					kind = "egg",
					key = egg,
					name = (Labels.pets.eggs :: { [string]: string })[egg] or egg,
					text = Labels.shop.egg,
					price = priceText(products[1].key),
					owned = false,
					index = index,
				})
			end
		end
	end

	local potions: { PotionCard } = {}
	local best = if data then Stats.highestStageClearedOf(data) else 0
	local trophies = if data then Stats.trophiesOf(data) else BigNum.ZERO
	for _, potion in Shop.default.potions() do
		local price = Shop.default.priceOf(potion.kind, best)
		table.insert(potions, {
			kind = potion.kind,
			name = (Labels.potions.names :: { [string]: string })[potion.kind] or potion.kind,
			text = string.format(
				Labels.shop.potion,
				factorText(Potions.default.factorOf(potion.kind)),
				(Labels.potions.boosts :: { [string]: string })[potion.kind] or potion.kind,
				math.floor(potion.seconds / 60)
			),
			price = NumberFormat.short(price),
			affordable = BigNum.gte(trophies, price),
		})
	end
	return { cards = cards, potions = potions }
end

return table.freeze(ShopView)
