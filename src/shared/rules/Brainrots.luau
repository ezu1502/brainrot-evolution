--!strict
--[[
	The Brainrots (Phase 6): characters bought with Trophies, once; the one
	equipped is the click's base (Power per click before the multipliers).
	Pure and shared: the server sells and equips with it, the client shows
	the same numbers. The rows are in Balance.brainrots, in podium order.

	No Brainrot equipped: the base is Balance.click.power (1). A Brainrot can
	be skipped; each costs about three times the one before, so it rarely
	pays to. Brainrots are kept after a Rebirth.

	  Brainrots.default                  from Balance.brainrots
	  Brainrots.new(rows, stages?) / Brainrots.validate(rows)
	      stages: the Stage rules whose rewards set the prices

	  rules.ids() -> { string }          in podium order
	  rules.has(id) -> boolean
	  rules.count() -> number
	  rules.indexOf(id) -> number        its podium (1 = the first)
	  rules.idAt(index) -> string?
	  rules.baseOf(id) -> number
	  rules.priceOf(id) -> BigNum        Trophies

	An unknown id is a bug: it raises.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Stages = require(script.Parent.Stages)

export type Rules = {
	read ids: () -> { string },
	read has: (id: string) -> boolean,
	read count: () -> number,
	read indexOf: (id: string) -> number,
	read idAt: (index: number) -> string?,
	read baseOf: (id: string) -> number,
	read priceOf: (id: string) -> BigNum.BigNum,
}

type Row = { id: string, index: number, base: number, price: BigNum.BigNum }

local Brainrots = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Returns nil if the rows are valid, otherwise the reason.
function Brainrots.validate(rows: unknown): string?
	if type(rows) ~= "table" then
		return "brainrots must be a list"
	end
	local seen: { [string]: boolean } = {}
	for index, row in rows :: { any } do
		local where = `brainrot {index}`
		if type(row) ~= "table" then
			return `{where} must be a table`
		end
		if type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 32 then
			return `{where}: id must be a short text of letters, digits or _`
		end
		where = `brainrot {row.id}`
		if seen[row.id] then
			return `{where} is listed twice`
		end
		seen[row.id] = true
		if not isFinite(row.base) or row.base <= 0 then
			return `{where}: base must be a finite number > 0`
		end
		if not isFinite(row.price) or row.price < 1 or row.price % 1 ~= 0 then
			return `{where}: price must be a whole Stage >= 1`
		end
	end
	return nil
end

-- Raises with the reason if the rows are invalid.
function Brainrots.new(rows: any, stages: Stages.Rules?): Rules
	local problem = Brainrots.validate(rows)
	if problem then
		error(`Brainrots.new: {problem}`, 2)
	end
	local stageRules = stages or Stages.default
	local order: { string } = {}
	local byId: { [string]: Row } = {}
	for index, row in rows :: { any } do
		table.insert(order, row.id)
		byId[row.id] = { id = row.id, index = index, base = row.base, price = stageRules.rewardOf(row.price, 1) }
	end
	table.freeze(order)

	local function rowOf(id: string): Row
		local row = byId[id]
		if not row then
			error(`Brainrots: unknown brainrot {tostring(id)}`, 3)
		end
		return row
	end

	return table.freeze({
		ids = function(): { string }
			return order
		end,
		has = function(id: string): boolean
			return byId[id] ~= nil
		end,
		count = function(): number
			return #order
		end,
		indexOf = function(id: string): number
			return rowOf(id).index
		end,
		idAt = function(index: number): string?
			return order[index]
		end,
		baseOf = function(id: string): number
			return rowOf(id).base
		end,
		priceOf = function(id: string): BigNum.BigNum
			return rowOf(id).price
		end,
	})
end

Brainrots.default = Brainrots.new(Balance.brainrots)

return table.freeze(Brainrots)
