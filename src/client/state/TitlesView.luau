--!strict
--[[
	What the TITLES panel shows, from the player's data (Phase 7). Pure, so
	it is tested without a screen; the panel only draws it.

	  TitlesView.nameOf(id) -> string
	  TitlesView.screen(data, status) -> Screen   the panel (board 22):
	      mine     the titles owned, the strongest first
	      catalog  every title (decided 2026-12-12), in Balance order, each
	               with its chance; those not had yet are censored (name
	               nil), and a Secret shows only once owned (and never its
	               chance)
	      chips    the chance of each rarity after Title Luck, no Secret
	  TitlesView.canRoll(data, status) -> boolean   the roll can be paid
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Draw = require(ReplicatedStorage.Shared.rules.Draw)
local Titles = require(ReplicatedStorage.Shared.rules.Titles)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Tile = {
	id: string,
	name: string?, -- nil: censored (not had yet)
	rarity: string,
	multiplier: number,
	chance: number?, -- % after Title Luck; nil for a Secret
	owned: boolean,
	equipped: boolean,
}

export type Screen = {
	equipped: { id: string, name: string, rarity: string, multiplier: number }?,
	chips: { { rarity: string, chance: number } },
	luck: number,
	price: BigNum.BigNum,
	canRoll: boolean,
	owned: number, -- for "Collection N / M"
	total: number,
	mine: { Tile },
	catalog: { Tile },
}

local TitlesView = {}

local rules = Titles.default
local SECRET = "secret"

function TitlesView.nameOf(id: string): string
	return (Labels.titles.names :: { [string]: string })[id] or id
end

function TitlesView.canRoll(data: any, status: string?): boolean
	return status == "ready" and BigNum.gte(Stats.trophiesOf(data), rules.rollPrice())
end

function TitlesView.screen(data: any, status: string?): Screen
	local luck = Stats.titleLuckOf(data)
	local chances: { [string]: number } = {}
	local perRarity: { [string]: number } = {}
	for _, entry in Draw.chances(rules.entries(), luck) do
		chances[entry.id] = entry.chance
		perRarity[entry.rarity] = (perRarity[entry.rarity] or 0) + entry.chance
	end
	local chips = {}
	for _, rarity in Draw.rarities() do
		if rarity ~= SECRET and perRarity[rarity] then
			table.insert(chips, { rarity = rarity, chance = perRarity[rarity] })
		end
	end

	local equippedId = Stats.equippedTitleOf(data)
	local mine: { Tile } = {}
	local catalog: { Tile } = {}
	for _, id in rules.list() do
		local title = rules.title(id)
		local owned = Stats.ownsTitle(data, id)
		if title.rarity ~= SECRET or owned then
			local tile: Tile = {
				id = id,
				name = if owned then TitlesView.nameOf(id) else nil,
				rarity = title.rarity,
				multiplier = title.multiplier,
				chance = if title.rarity == SECRET then nil else chances[id],
				owned = owned,
				equipped = owned and id == equippedId,
			}
			table.insert(catalog, tile)
			if owned then
				table.insert(mine, tile)
			end
		end
	end
	table.sort(mine, function(a: Tile, b: Tile): boolean
		if a.multiplier ~= b.multiplier then
			return a.multiplier > b.multiplier
		end
		return a.id < b.id
	end)

	local equipped = nil
	if equippedId and rules.has(equippedId) then
		local title = rules.title(equippedId)
		equipped = { id = equippedId, name = TitlesView.nameOf(equippedId), rarity = title.rarity, multiplier = title.multiplier }
	end
	local price = rules.rollPrice()
	return {
		equipped = equipped,
		chips = chips,
		luck = luck,
		price = price,
		canRoll = TitlesView.canRoll(data, status),
		owned = #mine,
		total = #catalog,
		mine = mine,
		catalog = catalog,
	}
end

return table.freeze(TitlesView)
