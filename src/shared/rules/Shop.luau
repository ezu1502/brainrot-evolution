--!strict
--[[
	The SHOP's Trophy part (Phase 9, decided 2026-12-16): potions bought with
	Trophies, priced from the player's best Stage so they follow the
	progress. Pure and shared: the server decides with it, the client shows
	the same prices. The rows are in Balance.shop.

	  Shop.default                      from Balance.shop
	  Shop.new(config, potions?, rewards?) / Shop.validate(config, potions?)

	  rules.potions() -> { Potion }     in Balance order
	  rules.potion(kind) -> Potion?     nil: not sold
	  rules.priceOf(kind, bestStage) -> BigNum   raises if not sold
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Potions = require(script.Parent.Potions)
local Rewards = require(script.Parent.Rewards)

export type Potion = { kind: string, seconds: number, price: number }

export type Rules = {
	read potions: () -> { Potion },
	read potion: (kind: string) -> Potion?,
	read priceOf: (kind: string, bestStage: number) -> BigNum.BigNum,
}

local Shop = {}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- Returns nil if the config is valid, otherwise the reason.
function Shop.validate(config: any, potions: Potions.Rules?): string?
	local potionRules = potions or Potions.default
	if type(config) ~= "table" or type(config.potions) ~= "table" then
		return "shop must have potions"
	end
	local seen: { [string]: boolean } = {}
	for index, row in config.potions do
		if type(row) ~= "table" or type(row.kind) ~= "string" or not potionRules.has(row.kind) then
			return `shop potion {index}: kind must be a potion of Balance.potions`
		end
		if seen[row.kind] then
			return `shop potion {row.kind} is listed twice`
		end
		seen[row.kind] = true
		if not isPositive(row.seconds) or row.seconds % 1 ~= 0 then
			return `shop potion {row.kind}: seconds must be a whole number > 0`
		end
		if not isPositive(row.price) then
			return `shop potion {row.kind}: price must be a number > 0`
		end
	end
	return nil
end

function Shop.new(config: any, potions: Potions.Rules?, rewards: Rewards.Rules?): Rules
	local problem = Shop.validate(config, potions)
	if problem then
		error(`Shop.new: {problem}`, 2)
	end
	local rewardRules = rewards or Rewards.default
	local list: { Potion } = {}
	local byKind: { [string]: Potion } = {}
	for _, row in config.potions do
		local potion: Potion = table.freeze({ kind = row.kind, seconds = row.seconds, price = row.price })
		table.insert(list, potion)
		byKind[row.kind] = potion
	end
	table.freeze(list)

	return table.freeze({
		potions = function(): { Potion }
			return list
		end,
		potion = function(kind: string): Potion?
			return byKind[kind]
		end,
		priceOf = function(kind: string, bestStage: number): BigNum.BigNum
			local potion = byKind[kind]
			if potion == nil then
				error(`Shop: {tostring(kind)} is not sold`, 2)
			end
			-- The same Trophies as a reward of `price` times the best pad.
			return rewardRules.trophiesOf({ trophies = potion.price }, bestStage)
		end,
	})
end

Shop.default = Shop.new(Balance.shop)

return table.freeze(Shop)
