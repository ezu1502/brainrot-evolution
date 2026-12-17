--!strict
--[[
	Rankings (Phase 10, decided 2026-12-17): the boards, what each ranks and
	how a score fits an OrderedDataStore (whole numbers only). Pure and
	shared: the server writes and reads with it, the client shows the same
	values. The rows are in Balance.rankings.

	  Rankings.default                  from Balance.rankings
	  Rankings.new(config) / Rankings.validate(config)
	  Rankings.encodePower(power) -> number   a BigNum as a whole number that
	                                    sorts the same (exponent, then the
	                                    first 9 digits)
	  Rankings.decodePower(score) -> BigNum   back, to 9 digits

	  rules.boards() -> { Board }       in Balance order
	  rules.board(id) -> Board?
	  rules.scoreOf(id, data) -> number   a player's score on that board
	  rules.valueOf(id, score) -> BigNum  a score as the value it stands for
	  rules.storeName(id, now) -> string  the store of the period `now` is in
	                                    ("Rank_power_all", "Rank_power_w2903")
	  rules.writeEvery() / readEvery() / top() -> number

	A weekly board later is a row with period = "week": its store's name
	changes every Monday (UTC), so it starts empty.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Stats = require(script.Parent.Stats)

export type Board = { id: string, score: string, period: string }

export type Rules = {
	read boards: () -> { Board },
	read board: (id: string) -> Board?,
	read scoreOf: (id: string, data: any) -> number,
	read valueOf: (id: string, score: number) -> BigNum.BigNum,
	read storeName: (id: string, now: number) -> string,
	read writeEvery: () -> number,
	read readEvery: () -> number,
	read top: () -> number,
}

local Rankings = {}

-- What a board can rank, read from the data.
local SCORES: { [string]: (data: any) -> number } = {
	bestPower = function(data: any): number
		return Rankings.encodePower(Stats.bestPowerOf(data))
	end,
	rebirths = function(data: any): number
		return Stats.rebirthsOf(data)
	end,
	robuxSpent = function(data: any): number
		return Stats.robuxSpentOf(data)
	end,
}
local PERIODS = { all = true, week = true }

-- The digits of the mantissa kept (9): 1.23456789 -> 123456789.
local DIGITS = 1e8
local SPAN = 1e9
-- Above this exponent the score would not be exact (2^53).
local MAX_EXPONENT = 9e6 - 1

function Rankings.encodePower(power: BigNum.BigNum): number
	if BigNum.isZero(power) then
		return 0
	end
	local exponent = math.min(power.e, MAX_EXPONENT)
	if power.e < 0 then
		return 0 -- below 1: a Power is whole, so this never happens
	end
	local digits = math.clamp(math.floor(power.m * DIGITS + 1e-6), DIGITS, SPAN - 1)
	return exponent * SPAN + digits
end

function Rankings.decodePower(score: number): BigNum.BigNum
	if type(score) ~= "number" or score < DIGITS or score ~= score or score == math.huge then
		return BigNum.ZERO
	end
	local exponent = math.floor(score / SPAN)
	local digits = score - exponent * SPAN
	if digits < DIGITS then
		return BigNum.ZERO
	end
	return BigNum.new(digits / DIGITS, exponent)
end

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- Returns nil if the config is valid, otherwise the reason.
function Rankings.validate(config: any): string?
	if type(config) ~= "table" or type(config.boards) ~= "table" or #config.boards == 0 then
		return "rankings must have boards"
	end
	if not PERIODS[config.period] then
		return "rankings.period must be all or week"
	end
	local seen: { [string]: boolean } = {}
	for index, row in config.boards do
		if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 24 then
			return `ranking {index}: id must be a short text of letters, digits or _`
		end
		if seen[row.id] then
			return `ranking {row.id} is listed twice`
		end
		seen[row.id] = true
		if SCORES[row.score] == nil then
			return `ranking {row.id}: score must be bestPower, rebirths or robuxSpent`
		end
		if row.period ~= nil and not PERIODS[row.period] then
			return `ranking {row.id}: period must be all or week`
		end
	end
	if not isPositive(config.writeEvery) or not isPositive(config.readEvery) then
		return "rankings.writeEvery and readEvery must be numbers > 0"
	end
	if type(config.top) ~= "number" or config.top < 1 or config.top > 100 or config.top % 1 ~= 0 then
		return "rankings.top must be a whole number from 1 to 100"
	end
	return nil
end

function Rankings.new(config: any): Rules
	local problem = Rankings.validate(config)
	if problem then
		error(`Rankings.new: {problem}`, 2)
	end
	local list: { Board } = {}
	local byId: { [string]: Board } = {}
	for _, row in config.boards do
		local board: Board = table.freeze({ id = row.id, score = row.score, period = row.period or config.period })
		table.insert(list, board)
		byId[row.id] = board
	end
	table.freeze(list)

	local function boardOf(id: string): Board
		local board = byId[id]
		if board == nil then
			error(`Rankings: unknown board {tostring(id)}`, 3)
		end
		return board
	end

	return table.freeze({
		boards = function(): { Board }
			return list
		end,
		board = function(id: string): Board?
			return byId[id]
		end,
		scoreOf = function(id: string, data: any): number
			return SCORES[boardOf(id).score](data)
		end,
		valueOf = function(id: string, score: number): BigNum.BigNum
			if boardOf(id).score == "bestPower" then
				return Rankings.decodePower(score)
			end
			if type(score) ~= "number" or score < 0 or score ~= score or score == math.huge then
				return BigNum.ZERO
			end
			return BigNum.fromNumber(math.floor(score))
		end,
		storeName = function(id: string, now: number): string
			local board = boardOf(id)
			if board.period == "week" then
				-- Day 0 (1970-01-01) was a Thursday: +3 makes weeks start on Monday.
				local week = math.floor((math.floor(now / 86400) + 3) / 7)
				return `Rank_{id}_w{week}`
			end
			return `Rank_{id}_all`
		end,
		writeEvery = function(): number
			return config.writeEvery
		end,
		readEvery = function(): number
			return config.readEvery
		end,
		top = function(): number
			return config.top
		end,
	})
end

Rankings.default = Rankings.new(Balance.rankings)

return table.freeze(Rankings)
