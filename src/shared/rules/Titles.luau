--!strict
--[[
	Titles (Phase 7): what each title is worth, what a roll costs and the
	chances of each title. Pure and shared: the server decides with it, the
	client shows the same numbers. The rows are in Balance.titles.

	A rarity's chance is shared equally by its titles (Balance.titles.chances);
	Title Luck works on those chances through shared/rules/Draw.

	  Titles.default                    from Balance.titles
	  Titles.new(config, stages?) / Titles.validate(config)

	  rules.title(id) -> { rarity, multiplier }   raises if unknown
	  rules.has(id) -> boolean
	  rules.list() -> { id }            in Balance order
	  rules.count() -> number
	  rules.multiplierOf(id) -> number
	  rules.rollPrice() -> BigNum
	  rules.entries() -> { Draw.Entry } for Draw.chances
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Draw = require(script.Parent.Draw)
local Stages = require(script.Parent.Stages)

export type Title = { rarity: string, multiplier: number }

export type Rules = {
	read title: (id: string) -> Title,
	read has: (id: string) -> boolean,
	read list: () -> { string },
	read count: () -> number,
	read multiplierOf: (id: string) -> number,
	read rollPrice: () -> BigNum.BigNum,
	read entries: () -> { Draw.Entry },
}

local Titles = {}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- The draw entries of a config already checked row by row.
local function entriesOf(config: any): { Draw.Entry }
	local perRarity: { [string]: number } = {}
	for _, row in config.list do
		perRarity[row.rarity] = (perRarity[row.rarity] or 0) + 1
	end
	local entries: { Draw.Entry } = {}
	for _, row in config.list do
		table.insert(entries, {
			id = row.id,
			rarity = row.rarity,
			chance = config.chances[row.rarity] / perRarity[row.rarity],
		})
	end
	return entries
end

-- Returns nil if the config is valid, otherwise the reason.
function Titles.validate(config: any): string?
	if type(config) ~= "table" then
		return "titles must be a table"
	end
	if not isPositive(config.price) or config.price % 1 ~= 0 then
		return "price must be a whole Stage >= 1"
	end
	if not isPositive(config.autoRollEvery) then
		return "autoRollEvery must be a number > 0"
	end
	if type(config.chances) ~= "table" then
		return "chances must be a table of rarities"
	end
	for rarity, chance in config.chances do
		if type(rarity) ~= "string" or not pcall(Draw.sellFactor, rarity) then
			return `chances: unknown rarity {tostring(rarity)}`
		end
		if not isPositive(chance) then
			return `chances: {rarity} must be a number > 0`
		end
	end
	if type(config.list) ~= "table" or #config.list == 0 then
		return "list must name the titles"
	end
	local seen: { [string]: boolean } = {}
	local used: { [string]: boolean } = {}
	for index, row in config.list do
		if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 32 then
			return `title {index}: id must be a short text of letters, digits or _`
		end
		if seen[row.id] then
			return `title {row.id} is listed twice`
		end
		seen[row.id] = true
		if config.chances[row.rarity] == nil then
			return `title {row.id}: rarity {tostring(row.rarity)} has no chance`
		end
		if not isPositive(row.multiplier) then
			return `title {row.id}: multiplier must be a number > 0`
		end
		used[row.rarity] = true
	end
	for rarity in config.chances do
		if not used[rarity] then
			return `chances: no title is {rarity}`
		end
	end
	return Draw.validate(entriesOf(config))
end

function Titles.new(config: any, stages: Stages.Rules?): Rules
	local problem = Titles.validate(config)
	if problem then
		error(`Titles.new: {problem}`, 2)
	end
	local stageRules = stages or Stages.default
	local byId: { [string]: Title } = {}
	local order: { string } = {}
	for _, row in config.list do
		byId[row.id] = table.freeze({ rarity = row.rarity, multiplier = row.multiplier })
		table.insert(order, row.id)
	end
	table.freeze(order)
	local entries = entriesOf(config)
	for _, entry in entries do
		table.freeze(entry)
	end
	table.freeze(entries)
	local price = stageRules.rewardOf(config.price, 1)

	local function titleOf(id: string): Title
		local title = byId[id]
		if not title then
			error(`Titles: unknown title {tostring(id)}`, 3)
		end
		return title
	end

	return table.freeze({
		title = function(id: string): Title
			return titleOf(id)
		end,
		has = function(id: string): boolean
			return byId[id] ~= nil
		end,
		list = function(): { string }
			return order
		end,
		count = function(): number
			return #order
		end,
		multiplierOf = function(id: string): number
			return titleOf(id).multiplier
		end,
		rollPrice = function(): BigNum.BigNum
			return price
		end,
		entries = function(): { Draw.Entry }
			return entries
		end,
	})
end

Titles.default = Titles.new(Balance.titles)

return table.freeze(Titles)
