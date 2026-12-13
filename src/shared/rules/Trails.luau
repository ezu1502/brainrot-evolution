--!strict
--[[
	Trails (Phase 7, decided 2026-12-12): bought with Trophies, no rarity, a
	ladder of about 5 per world. Pure and shared: the server decides with it,
	the client shows the same numbers. The rows are in Balance.trails.

	  Trails.default                    from Balance.trails
	  Trails.new(config, stages?) / Trails.validate(config)

	  rules.trail(id) -> Trail          raises if unknown
	  rules.has(id) -> boolean
	  rules.list() -> { id }            in Balance order (the ladder)
	  rules.forSale(id) -> boolean      false for a special trail
	  rules.priceOf(id) -> BigNum       raises for a special trail
	  rules.multiplierOf(id) / rules.titleLuckOf(id) -> number
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Stages = require(script.Parent.Stages)

export type Trail = {
	world: number?, -- nil for a special trail
	price: BigNum.BigNum?, -- nil for a special trail (not sold)
	multiplier: number,
	titleLuck: number,
	special: boolean,
}

export type Rules = {
	read trail: (id: string) -> Trail,
	read has: (id: string) -> boolean,
	read list: () -> { string },
	read forSale: (id: string) -> boolean,
	read priceOf: (id: string) -> BigNum.BigNum,
	read multiplierOf: (id: string) -> number,
	read titleLuckOf: (id: string) -> number,
}

local Trails = {}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

local function isWhole(value: unknown): boolean
	return isPositive(value) and (value :: number) % 1 == 0
end

-- Returns nil if the config is valid, otherwise the reason.
function Trails.validate(config: any): string?
	if type(config) ~= "table" or type(config.list) ~= "table" or #config.list == 0 then
		return "trails must have a list"
	end
	local seen: { [string]: boolean } = {}
	for index, row in config.list do
		if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 32 then
			return `trail {index}: id must be a short text of letters, digits or _`
		end
		if seen[row.id] then
			return `trail {row.id} is listed twice`
		end
		seen[row.id] = true
		if not isPositive(row.multiplier) then
			return `trail {row.id}: multiplier must be a number > 0`
		end
		if not isPositive(row.titleLuck) or row.titleLuck < 1 then
			return `trail {row.id}: titleLuck must be a number >= 1 (Luck never lowers)`
		end
		if row.special ~= nil and row.special ~= true then
			return `trail {row.id}: special is true or left out`
		end
		if row.special then
			if row.price ~= nil or row.world ~= nil then
				return `trail {row.id}: a special trail has no world or price (it is not sold)`
			end
		else
			if not isWhole(row.world) then
				return `trail {row.id}: world must be a whole number >= 1`
			end
			if not isWhole(row.price) then
				return `trail {row.id}: price must be a whole Stage >= 1`
			end
		end
	end
	return nil
end

function Trails.new(config: any, stages: Stages.Rules?): Rules
	local problem = Trails.validate(config)
	if problem then
		error(`Trails.new: {problem}`, 2)
	end
	local stageRules = stages or Stages.default
	local byId: { [string]: Trail } = {}
	local order: { string } = {}
	for _, row in config.list do
		local trail: Trail = {
			world = row.world,
			price = if row.special then nil else stageRules.rewardOf(row.price, 1),
			multiplier = row.multiplier,
			titleLuck = row.titleLuck,
			special = row.special == true,
		}
		byId[row.id] = trail
		table.insert(order, row.id)
	end
	table.freeze(order)

	local function trailOf(id: string): Trail
		local trail = byId[id]
		if not trail then
			error(`Trails: unknown trail {tostring(id)}`, 3)
		end
		return trail
	end

	return table.freeze({
		trail = function(id: string): Trail
			return table.clone(trailOf(id)) -- a copy: the rules stay as they are
		end,
		has = function(id: string): boolean
			return byId[id] ~= nil
		end,
		list = function(): { string }
			return order
		end,
		forSale = function(id: string): boolean
			local trail = byId[id]
			return trail ~= nil and not trail.special
		end,
		priceOf = function(id: string): BigNum.BigNum
			local price = trailOf(id).price
			if price == nil then
				error(`Trails: {id} is not sold`, 2)
			end
			return price
		end,
		multiplierOf = function(id: string): number
			return trailOf(id).multiplier
		end,
		titleLuckOf = function(id: string): number
			return trailOf(id).titleLuck
		end,
	})
end

Trails.default = Trails.new(Balance.trails)

return table.freeze(Trails)
