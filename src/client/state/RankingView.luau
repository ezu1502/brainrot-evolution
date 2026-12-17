--!strict
--[[
	What a ranking board on the map shows (Phase 10, board 28), from the top
	the server sent and the player's own data. Pure, so it is tested without
	a screen.

	  RankingView.board(id, entries, myUserId, data) -> Board
	      entries  the top as the server sent it ({ u, n, s }), best first
	      data     the player's data (their own score, live), or nil
	  RankingView.valueText(id, score) -> "64K" / "R$ 299"

	The player's place: their rank when they are in the top read, otherwise
	"50+" (Roblox's ordered stores cannot tell a place further down).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Rankings = require(ReplicatedStorage.Shared.rules.Rankings)

export type Row = { rank: number, userId: number, name: string, value: string, me: boolean }

export type Board = {
	id: string,
	title: string,
	rows: { Row },
	youRank: string,
	youValue: string,
}

local RankingView = {}

function RankingView.valueText(id: string, score: number): string
	local text = NumberFormat.short(Rankings.default.valueOf(id, score))
	local board = Rankings.default.board(id)
	if board and board.score == "robuxSpent" then
		return string.format(Labels.ranking.robux, text)
	end
	return text
end

function RankingView.board(id: string, entries: { any }?, myUserId: number, data: any): Board
	local rows: { Row } = {}
	local myRank: number? = nil
	local limit = Rankings.default.top()
	for index, entry in entries or {} do
		if index > limit then
			break
		end
		if type(entry) == "table" and type(entry.u) == "number" and type(entry.s) == "number" then
			local me = entry.u == myUserId
			if me then
				myRank = index
			end
			table.insert(rows, {
				rank = index,
				userId = entry.u,
				name = if type(entry.n) == "string" then entry.n else "?",
				value = RankingView.valueText(id, entry.s),
				me = me,
			})
		end
	end
	local myScore = if data then Rankings.default.scoreOf(id, data) else 0
	return {
		id = id,
		title = (Labels.ranking.titles :: { [string]: string })[id] or string.upper(id),
		rows = rows,
		youRank = if myRank then string.format(Labels.ranking.place, myRank) else string.format(Labels.ranking.outside, limit),
		youValue = RankingView.valueText(id, myScore),
	}
end

return table.freeze(RankingView)
