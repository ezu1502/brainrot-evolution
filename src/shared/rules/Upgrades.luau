--!strict
--[[
	The Upgrades bought with Trophies (Phase 5, decided 2026-12-10): what each
	level is worth and what the next one costs. Pure and shared: the server
	sells with it, the client shows the same numbers. The rows are in
	Balance.upgrades; this module knows only the kinds of effect, so adding or
	removing an Upgrade never touches it.

	Every Upgrade is kept after a Rebirth (it is saved apart from the Power).

	  Upgrades.default                  from Balance.upgrades
	  Upgrades.new(rows) / Upgrades.validate(rows)

	  rules.ids() -> { string }         in the panel's order
	  rules.has(id) -> boolean
	  rules.maxLevel(id) -> number
	  rules.valueAt(id, level) -> number   the value at that level
	  rules.costOf(id, level) -> BigNum?   Trophies to go from `level` to the
	                                       next; nil at the last level
	  rules.kind(id) -> "add" | "subtract" | "multiply"

	An unknown id or a level outside 0..maxLevel is a bug: it raises.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

type BigNum = BigNum.BigNum

export type Kind = "add" | "subtract" | "multiply"

export type Rules = {
	read ids: () -> { string },
	read has: (id: string) -> boolean,
	read maxLevel: (id: string) -> number,
	read valueAt: (id: string, level: number) -> number,
	read costOf: (id: string, level: number) -> BigNum?,
	read kind: (id: string) -> Kind,
}

type Row = {
	id: string,
	kind: Kind,
	base: number,
	step: number,
	floor: number,
	factor: number,
	maxLevel: number,
	costFirst: number,
	costGrowth: number,
}

local Upgrades = {}

-- Below this, costs are rounded to whole Trophies.
local WHOLE_LIMIT = 1e15

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isWholeAtLeast(value: unknown, minimum: number): boolean
	return isFinite(value) and (value :: number) % 1 == 0 and (value :: number) >= minimum
end

-- Returns nil if the rows are valid, otherwise the reason.
function Upgrades.validate(rows: unknown): string?
	if type(rows) ~= "table" then
		return "upgrades must be a list"
	end
	local seen: { [string]: boolean } = {}
	for index, row in rows :: { any } do
		local where = `upgrade {index}`
		if type(row) ~= "table" then
			return `{where} must be a table`
		end
		if type(row.id) ~= "string" or row.id == "" then
			return `{where}: id must be a text`
		end
		where = `upgrade {row.id}`
		if seen[row.id] then
			return `{where} is listed twice`
		end
		seen[row.id] = true
		local effect = row.effect
		if type(effect) ~= "table" or not isFinite(effect.base) then
			return `{where}: effect.base must be a finite number`
		end
		if effect.kind == "add" or effect.kind == "subtract" then
			if not isFinite(effect.step) or effect.step <= 0 then
				return `{where}: effect.step must be a finite number > 0`
			end
			if effect.kind == "subtract" and (not isFinite(effect.floor) or effect.floor >= effect.base) then
				return `{where}: effect.floor must be a finite number below base`
			end
		elseif effect.kind == "multiply" then
			if not isFinite(effect.factor) or effect.factor <= 1 then
				return `{where}: effect.factor must be a finite number > 1`
			end
		else
			return `{where}: unknown effect.kind {tostring(effect.kind)}`
		end
		if not isWholeAtLeast(row.maxLevel, 1) then
			return `{where}: maxLevel must be a whole number >= 1`
		end
		local cost = row.cost
		if type(cost) ~= "table" or not isFinite(cost.first) or cost.first <= 0 then
			return `{where}: cost.first must be a finite number > 0`
		end
		if not isFinite(cost.growth) or cost.growth < 1 then
			return `{where}: cost.growth must be a finite number >= 1`
		end
	end
	return nil
end

-- Raises with the reason if the rows are invalid.
function Upgrades.new(rows: any): Rules
	local problem = Upgrades.validate(rows)
	if problem then
		error(`Upgrades.new: {problem}`, 2)
	end
	local order: { string } = {}
	local byId: { [string]: Row } = {}
	for _, row in rows :: { any } do
		table.insert(order, row.id)
		byId[row.id] = {
			id = row.id,
			kind = row.effect.kind,
			base = row.effect.base,
			step = row.effect.step or 0,
			floor = row.effect.floor or -math.huge,
			factor = row.effect.factor or 1,
			maxLevel = row.maxLevel,
			costFirst = row.cost.first,
			costGrowth = row.cost.growth,
		}
	end
	table.freeze(order)

	local function rowOf(id: string): Row
		local row = byId[id]
		if not row then
			error(`Upgrades: unknown upgrade {tostring(id)}`, 3)
		end
		return row
	end

	local function checkLevel(row: Row, level: number)
		if not isWholeAtLeast(level, 0) or level > row.maxLevel then
			error(`Upgrades: level {tostring(level)} is outside 0..{row.maxLevel} for {row.id}`, 3)
		end
	end

	local function ids(): { string }
		return order
	end

	local function has(id: string): boolean
		return byId[id] ~= nil
	end

	local function maxLevel(id: string): number
		return rowOf(id).maxLevel
	end

	local function kind(id: string): Kind
		return rowOf(id).kind
	end

	local function valueAt(id: string, level: number): number
		local row = rowOf(id)
		checkLevel(row, level)
		if row.kind == "add" then
			-- Rounded to 6 decimals so 1 + 0.1 x 3 reads 1.3, not 1.3000000000000003.
			return math.round((row.base + row.step * level) * 1e6) / 1e6
		elseif row.kind == "subtract" then
			return math.max(row.floor, math.round((row.base - row.step * level) * 1e6) / 1e6)
		end
		return row.base * row.factor ^ level
	end

	local function costOf(id: string, level: number): BigNum?
		local row = rowOf(id)
		checkLevel(row, level)
		if level >= row.maxLevel then
			return nil
		end
		local value = BigNum.mul(BigNum.fromNumber(row.costFirst), BigNum.pow(BigNum.fromNumber(row.costGrowth), level))
		local plain = BigNum.toNumber(value)
		if plain < WHOLE_LIMIT then
			return BigNum.fromNumber(math.floor(plain + 0.5 + 1e-9 * plain))
		end
		return value
	end

	return table.freeze({
		ids = ids,
		has = has,
		maxLevel = maxLevel,
		valueAt = valueAt,
		costOf = costOf,
		kind = kind,
	})
end

Upgrades.default = Upgrades.new(Balance.upgrades)

return table.freeze(Upgrades)
