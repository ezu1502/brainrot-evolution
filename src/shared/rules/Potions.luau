--!strict
--[[
	Potions (Phase 8, decided 2026-12-14): short boosts the game gives. Pure
	and shared; the rows are in Balance.potions.

	  Potions.default                   from Balance.potions
	  Potions.new(config) / Potions.validate(config)

	  rules.has(kind) -> boolean
	  rules.kinds() -> { kind }         in Balance order
	  rules.factorOf(kind) -> number    what it multiplies while active
	  rules.tickEvery() -> number       seconds between countdowns
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)

export type Rules = {
	read has: (kind: string) -> boolean,
	read kinds: () -> { string },
	read factorOf: (kind: string) -> number,
	read tickEvery: () -> number,
}

local Potions = {}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- Returns nil if the config is valid, otherwise the reason.
function Potions.validate(config: any): string?
	if type(config) ~= "table" or type(config.kinds) ~= "table" or #config.kinds == 0 then
		return "potions must have kinds"
	end
	if not isPositive(config.tickEvery) then
		return "tickEvery must be a number > 0"
	end
	local seen: { [string]: boolean } = {}
	for index, row in config.kinds do
		if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 32 then
			return `potion {index}: id must be a short text of letters, digits or _`
		end
		if seen[row.id] then
			return `potion {row.id} is listed twice`
		end
		seen[row.id] = true
		if not isPositive(row.factor) or row.factor < 1 then
			return `potion {row.id}: factor must be a number >= 1`
		end
	end
	return nil
end

function Potions.new(config: any): Rules
	local problem = Potions.validate(config)
	if problem then
		error(`Potions.new: {problem}`, 2)
	end
	local factors: { [string]: number } = {}
	local order: { string } = {}
	for _, row in config.kinds do
		factors[row.id] = row.factor
		table.insert(order, row.id)
	end
	table.freeze(order)
	local tick: number = config.tickEvery
	return table.freeze({
		has = function(kind: string): boolean
			return factors[kind] ~= nil
		end,
		kinds = function(): { string }
			return order
		end,
		factorOf = function(kind: string): number
			local factor = factors[kind]
			if not factor then
				error(`Potions: unknown potion {tostring(kind)}`, 2)
			end
			return factor
		end,
		tickEvery = function(): number
			return tick
		end,
	})
end

Potions.default = Potions.new(Balance.potions)

return table.freeze(Potions)
