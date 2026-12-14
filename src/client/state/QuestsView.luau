--!strict
--[[
	What the QUESTS panel shows (Phase 8, board 24), from the player's data.
	Pure, so it is tested without a screen.

	  QuestsView.screen(data, status, now, tab) -> Screen
	      tab: "daily", "weekly" or "history"; now: unix seconds (the
	      client's clock; the server decides)
	  QuestsView.waiting(data, now) -> number   quests done, not claimed
	  QuestsView.key(screen) -> string          what the rows look like (to
	      redraw only when it changes)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Quests = require(ReplicatedStorage.Shared.rules.Quests)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local RewardsView = require(script.Parent.RewardsView)

export type Row = {
	id: string,
	text: string,
	icon: string, -- the counter or stat
	have: number,
	goal: number,
	reward: string,
	state: string, -- "claim", "progress" or "claimed"
}

export type Screen = {
	tab: string,
	daily: { done: number, total: number },
	weekly: { done: number, total: number },
	info: string, -- the renewal countdown, or the history line
	rows: { Row },
	waiting: number,
}

local TEXT = Labels.quests
local DAY = 86400
local rules = Quests.default

local QuestsView = {}

local function textOf(quest: Quests.Quest): string
	local key = quest.counter or quest.stat or ""
	local pattern = if quest.counter then (TEXT.counters :: any)[key] else (TEXT.stats :: any)[key]
	return string.format(pattern or "%d", quest.goal)
end

-- The rows of a daily or weekly list, from the progress if it is current.
local function periodRows(data: any, list: { Quests.Quest }, current: boolean, progressKey: string, claimedKey: string): { Row }
	local quests = data.quests
	local best = Stats.highestStageClearedOf(data)
	local rows: { Row } = {}
	for _, quest in list do
		local have = if current then (quests[progressKey][quest.id] or 0) else 0
		local claimed = current and quests[claimedKey][quest.id] == true
		table.insert(rows, {
			id = quest.id,
			text = textOf(quest),
			icon = quest.counter :: string,
			have = math.min(have, quest.goal),
			goal = quest.goal,
			reward = RewardsView.rewardText(quest.reward, best),
			state = if claimed then "claimed" elseif have >= quest.goal then "claim" else "progress",
		})
	end
	return rows
end

local function historyRows(data: any): { Row }
	local best = Stats.highestStageClearedOf(data)
	local rows: { Row } = {}
	for _, quest in rules.openHistory(data) do
		local have = rules.statOf(data, quest.stat :: string)
		table.insert(rows, {
			id = quest.id,
			text = textOf(quest),
			icon = quest.stat :: string,
			have = math.min(have, quest.goal),
			goal = quest.goal,
			reward = RewardsView.rewardText(quest.reward, best),
			state = if have >= quest.goal then "claim" else "progress",
		})
	end
	return rows
end

local function count(rows: { Row }, states: { [string]: boolean }): number
	local total = 0
	for _, row in rows do
		if states[row.state] then
			total += 1
		end
	end
	return total
end

local function lists(data: any, now: number): ({ Row }, { Row }, number, number)
	local day = Rewards.default.dayOf(now)
	local week = rules.weekOf(day)
	local quests = data.quests
	local daily = periodRows(data, rules.dailyFor(day), quests.day == day, "daily", "dailyClaimed")
	local weekly = periodRows(data, rules.weeklyFor(week), quests.week == week, "weekly", "weeklyClaimed")
	return daily, weekly, day, week
end

function QuestsView.waiting(data: any, now: number): number
	local daily, weekly = lists(data, now)
	local claim = { claim = true }
	return count(daily, claim) + count(weekly, claim) + count(historyRows(data), claim)
end

function QuestsView.screen(data: any, status: string?, now: number, tab: string): Screen
	local daily, weekly, day, week = lists(data, now)
	local history = historyRows(data)
	local done = { claim = true, claimed = true }
	local rows, info
	if tab == "weekly" then
		rows = weekly
		local nextWeek = ((week + 1) * 7 + 4) * DAY
		info = string.format(TEXT.renewWeekly, RewardsView.clock(nextWeek - now))
	elseif tab == "history" then
		rows = history
		info = TEXT.historyInfo
	else
		rows = daily
		info = string.format(TEXT.renewDaily, RewardsView.clock((day + 1) * DAY - now))
	end
	if status ~= "ready" then
		-- Nothing can be claimed while the data cannot change.
		local frozen = {}
		for _, row in rows do
			local copy = table.clone(row)
			if copy.state == "claim" then
				copy.state = "progress"
			end
			table.insert(frozen, copy)
		end
		rows = frozen
	end
	local claim = { claim = true }
	return {
		tab = if tab == "weekly" or tab == "history" then tab else "daily",
		daily = { done = count(daily, done), total = #daily },
		weekly = { done = count(weekly, done), total = #weekly },
		info = info,
		rows = rows,
		waiting = count(daily, claim) + count(weekly, claim) + count(history, claim),
	}
end

function QuestsView.key(screen: Screen): string
	local parts = { screen.tab, tostring(screen.daily.done), tostring(screen.weekly.done) }
	for _, row in screen.rows do
		table.insert(parts, `{row.id}:{row.have}:{row.state}:{row.reward}`)
	end
	return table.concat(parts, ",")
end

return table.freeze(QuestsView)
