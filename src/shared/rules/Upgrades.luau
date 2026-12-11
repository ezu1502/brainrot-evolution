--!strict
--[[
	The Upgrades bought with Trophies (Phase 5): what each level is worth and
	what the next one costs. Pure and shared: the server sells with it, the
	client shows the same numbers. The rows are in Balance.upgrades; this
	module knows only the kinds of effect, so adding or removing an Upgrade
	never touches it.

	A row is a RANGE, not a step (decided 2026-12-11), so the number of
	levels can change alone and everything else stays coherent:
	  levels   how many levels can be bought
	  effect   { kind, from, to }: the value at level 0 and at the last level
	             add       even steps: from + (to - from) x level / levels
	                       (`to` may be below `from`: a wait that shrinks)
	             multiply  the same factor each level (x1 -> x2 -> x4...)
	  price    points { at = value, stage = Stage }: the level that brings
	           the value to `at` costs what that Stage's Return Pad pays
	           (Balance.stages.trophies; a Stage may be fractional). The first
	           point is at `from`, the last at `to`; between points prices
	           grow evenly, so more points bend the curve (steeper at the
	           top, for instance).

	Every Upgrade is kept after a Rebirth (it is saved apart from the Power).

	  Upgrades.default                  from Balance.upgrades
	  Upgrades.new(rows, trophies?) / Upgrades.validate(rows)
	      trophies: { first, growth } of the Stage rewards (default
	      Balance.stages.trophies)

	  rules.ids() -> { string }         in the panel's order
	  rules.has(id) -> boolean
	  rules.maxLevel(id) -> number
	  rules.valueAt(id, level) -> number   the value at that level
	  rules.costOf(id, level) -> BigNum?   Trophies to go from `level` to the
	                                       next; nil at the last level
	  rules.kind(id) -> "add" | "multiply"

	An unknown id or a level outside 0..maxLevel is a bug: it raises.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

type BigNum = BigNum.BigNum

export type Kind = "add" | "multiply"

export type Rules = {
	read ids: () -> { string },
	read has: (id: string) -> boolean,
	read maxLevel: (id: string) -> number,
	read valueAt: (id: string, level: number) -> number,
	read costOf: (id: string, level: number) -> BigNum?,
	read kind: (id: string) -> Kind,
}

type Point = { at: number, stage: number }

type Row = {
	id: string,
	kind: Kind,
	from: number,
	to: number,
	levels: number,
	points: { Point },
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

-- Drops float noise: 1 + 0.1 x 3 reads 1.3, 2 ^ 3 reads 8.
local function clean(value: number): number
	-- 14 digits: enough to drop the noise, and whole numbers up to 2^40 stay exact.
	return tonumber(string.format("%.14g", value)) :: number
end

-- Where a value sits along its range: plain for add, in powers for multiply.
local function place(kind: string, value: number): number
	return if kind == "multiply" then math.log(value) else value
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
		if not isWholeAtLeast(row.levels, 1) then
			return `{where}: levels must be a whole number >= 1`
		end
		local effect = row.effect
		if type(effect) ~= "table" or not isFinite(effect.from) or not isFinite(effect.to) or effect.from == effect.to then
			return `{where}: effect.from and effect.to must be different finite numbers`
		end
		if effect.kind == "multiply" then
			if effect.from <= 0 or effect.to <= 0 then
				return `{where}: a multiply effect must stay above 0`
			end
		elseif effect.kind ~= "add" then
			return `{where}: unknown effect.kind {tostring(effect.kind)}`
		end
		local points = row.price
		if type(points) ~= "table" or #points < 2 then
			return `{where}: price needs at least two points`
		end
		local direction = if effect.to > effect.from then 1 else -1
		for at, point in points do
			if type(point) ~= "table" or not isFinite(point.at) or not isFinite(point.stage) or point.stage < 1 then
				return `{where}: price point {at} needs a finite at and a Stage >= 1`
			end
			local previous = points[at - 1]
			if previous and (point.at - previous.at) * direction <= 0 then
				return `{where}: price points must go from effect.from to effect.to in order`
			end
			if previous and point.stage < previous.stage then
				return `{where}: a price point's Stage cannot be below the one before`
			end
		end
		if points[1].at ~= effect.from or points[#points].at ~= effect.to then
			return `{where}: the price points must start at effect.from and end at effect.to`
		end
	end
	return nil
end

-- Raises with the reason if the rows are invalid.
function Upgrades.new(rows: any, trophies: { first: number, growth: number }?): Rules
	local problem = Upgrades.validate(rows)
	if problem then
		error(`Upgrades.new: {problem}`, 2)
	end
	local reward = trophies or Balance.stages.trophies
	local log10First = math.log10(reward.first)
	local log10Growth = math.log10(reward.growth)

	local order: { string } = {}
	local byId: { [string]: Row } = {}
	for _, row in rows :: { any } do
		table.insert(order, row.id)
		local points: { Point } = {}
		for _, point in row.price do
			table.insert(points, { at = point.at, stage = point.stage })
		end
		byId[row.id] = {
			id = row.id,
			kind = row.effect.kind,
			from = row.effect.from,
			to = row.effect.to,
			levels = row.levels,
			points = points,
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
		if not isWholeAtLeast(level, 0) or level > row.levels then
			error(`Upgrades: level {tostring(level)} is outside 0..{row.levels} for {row.id}`, 3)
		end
	end

	local function value(row: Row, level: number): number
		local share = level / row.levels
		if row.kind == "multiply" then
			return clean(row.from * (row.to / row.from) ^ share)
		end
		return clean(row.from + (row.to - row.from) * share)
	end

	-- What the Return Pad of a (maybe fractional) Stage pays.
	local function stageReward(stage: number): BigNum
		local digits = log10First + (stage - 1) * log10Growth
		local exponent = math.floor(digits)
		local amount = BigNum.new(10 ^ (digits - exponent), exponent)
		local plain = BigNum.toNumber(amount)
		if plain < WHOLE_LIMIT then
			return BigNum.fromNumber(math.max(1, math.floor(plain + 0.5 + 1e-9 * plain)))
		end
		return amount
	end

	-- The Stage whose reward a level reaching `reached` costs.
	local function stageFor(row: Row, reached: number): number
		local where = place(row.kind, reached)
		local points = row.points
		for index = 2, #points do
			local low, high = points[index - 1], points[index]
			local a, b = place(row.kind, low.at), place(row.kind, high.at)
			local share = (where - a) / (b - a)
			if share <= 1 + 1e-9 or index == #points then
				return low.stage + (high.stage - low.stage) * math.clamp(share, 0, 1)
			end
		end
		return points[#points].stage
	end

	local function ids(): { string }
		return order
	end

	local function has(id: string): boolean
		return byId[id] ~= nil
	end

	local function maxLevel(id: string): number
		return rowOf(id).levels
	end

	local function kind(id: string): Kind
		return rowOf(id).kind
	end

	local function valueAt(id: string, level: number): number
		local row = rowOf(id)
		checkLevel(row, level)
		return value(row, level)
	end

	local function costOf(id: string, level: number): BigNum?
		local row = rowOf(id)
		checkLevel(row, level)
		if level >= row.levels then
			return nil
		end
		return stageReward(stageFor(row, value(row, level + 1)))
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
