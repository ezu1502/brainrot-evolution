--!strict
--[[
	Quests (Phase 8, decided 2026-12-14/15). Pure and shared: the server
	decides with it, the client shows the same. Rows in Balance.quests.

	Daily and weekly quests are drawn from their pools by the date, so every
	player gets the same ones the same day (week, from Monday 00:00 UTC);
	the data keeps only the progress. History quests are milestones in
	order, read from the data (stats), shown a few at a time.

	  Quests.default                    from Balance.quests
	  Quests.new(config) / Quests.validate(config)
	  Quests.COUNTERS / Quests.STATS    what can be counted / read

	  rules.dailyFor(day) -> { Quest }  the day's quests (rules.dayOf: UTC)
	  rules.weeklyFor(week) -> { Quest }
	  rules.weekOf(day) -> number       weeks start on Mondays
	  rules.history() -> { Quest }      in order
	  rules.historyShown() -> number
	  rules.flushEvery() -> number
	  rules.find(id) -> (Quest?, kind?) kind "daily", "weekly" or "history"
	  rules.statOf(data, stat) -> number
	  rules.renew(section, day, week)   starts the new day's / week's
	                                    progress in (a draft of) the section
	  rules.openHistory(data) -> { Quest }   the next ones not claimed
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rewards = require(script.Parent.Rewards)

export type Quest = {
	id: string,
	counter: string?, -- daily and weekly
	stat: string?, -- history
	goal: number,
	reward: Rewards.Reward,
}

export type Rules = {
	read dailyFor: (day: number) -> { Quest },
	read weeklyFor: (week: number) -> { Quest },
	read weekOf: (day: number) -> number,
	read history: () -> { Quest },
	read historyShown: () -> number,
	read flushEvery: () -> number,
	read find: (id: string) -> (Quest?, string?),
	read statOf: (data: any, stat: string) -> number,
	read renew: (section: any, day: number, week: number) -> (),
	read openHistory: (data: any) -> { Quest },
}

local Quests = {}

Quests.COUNTERS = table.freeze({
	enemies = true,
	stages = true,
	bosses = true,
	padRewards = true,
	eggs = true,
	titleRolls = true,
	clicks = true,
	fusions = true,
	playtime = true,
})

local function countOf(map: unknown): number
	local count = 0
	if type(map) == "table" then
		for _ in map :: { [any]: any } do
			count += 1
		end
	end
	return count
end

-- What a history quest reads from the data. Kept here (not in Stats) so
-- Stats stays free of the quests.
local STAT_READERS: { [string]: (data: any) -> number } = {
	rebirths = function(data: any): number
		return data.stats.rebirths
	end,
	highestStage = function(data: any): number
		return data.stats.highestStageCleared
	end,
	brainrots = function(data: any): number
		return countOf(data.stats.brainrots and data.stats.brainrots.owned)
	end,
	pets = function(data: any): number
		return countOf(data.pets and data.pets.owned)
	end,
	titles = function(data: any): number
		return countOf(data.titles and data.titles.owned)
	end,
	trails = function(data: any): number
		return countOf(data.trails and data.trails.owned)
	end,
	upgradeLevels = function(data: any): number
		local total = 0
		for _, level in data.stats.upgrades or {} do
			if type(level) == "number" then
				total += level
			end
		end
		return total
	end,
}
Quests.STATS = table.freeze((function()
	local names = {}
	for name in STAT_READERS do
		names[name] = true
	end
	return names
end)())

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 1 and value % 1 == 0 and value < math.huge
end

-- Returns nil if the config is valid, otherwise the reason.
function Quests.validate(config: any): string?
	if type(config) ~= "table" then
		return "quests must be a table"
	end
	for _, key in { "dailyCount", "weeklyCount", "historyShown" } do
		if not isWhole(config[key]) then
			return `{key} must be a whole number >= 1`
		end
	end
	if type(config.flushEvery) ~= "number" or config.flushEvery <= 0 then
		return "flushEvery must be a number > 0"
	end
	local seen: { [string]: boolean } = {}
	for _, kind in { "daily", "weekly", "history" } do
		local list = config[kind]
		if type(list) ~= "table" or #list == 0 then
			return `{kind} must list quests`
		end
		for index, row in list do
			if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") or #row.id > 32 then
				return `{kind} quest {index}: id must be a short text of letters, digits or _`
			end
			if seen[row.id] then
				return `quest {row.id} is listed twice`
			end
			seen[row.id] = true
			if kind == "history" then
				if type(row.stat) ~= "string" or not STAT_READERS[row.stat] then
					return `quest {row.id}: unknown stat {tostring(row.stat)}`
				end
			elseif type(row.counter) ~= "string" or not (Quests.COUNTERS :: any)[row.counter] then
				return `quest {row.id}: unknown counter {tostring(row.counter)}`
			end
			if not isWhole(row.goal) then
				return `quest {row.id}: goal must be a whole number >= 1`
			end
			local problem = Rewards.validateReward(row.reward)
			if problem then
				return `quest {row.id}: {problem}`
			end
		end
	end
	if config.dailyCount > #config.daily or config.weeklyCount > #config.weekly then
		return "a pool must hold at least as many quests as are drawn"
	end
	return nil
end

-- `count` rows of `pool`, drawn by `seed`: the same seed, the same draw.
local function draw(pool: { Quest }, count: number, seed: number): { Quest }
	local order = {}
	for index = 1, #pool do
		order[index] = index
	end
	local random = Random.new(seed)
	for index = #order, 2, -1 do
		local other = random:NextInteger(1, index)
		order[index], order[other] = order[other], order[index]
	end
	local picked: { Quest } = {}
	for index = 1, count do
		table.insert(picked, pool[order[index]])
	end
	return picked
end

function Quests.new(config: any): Rules
	local problem = Quests.validate(config)
	if problem then
		error(`Quests.new: {problem}`, 2)
	end
	local kinds: { [string]: string } = {}
	local byId: { [string]: Quest } = {}
	for _, kind in { "daily", "weekly", "history" } do
		for _, row in config[kind] do
			kinds[row.id] = kind
			byId[row.id] = row
		end
	end
	local dailyCache: { [number]: { Quest } } = {}
	local weeklyCache: { [number]: { Quest } } = {}

	local function weekOf(day: number): number
		-- Day 4 of the epoch (1970-01-05) was a Monday.
		return (day - 4) // 7
	end

	local rules = {}

	function rules.dailyFor(day: number): { Quest }
		local cached = dailyCache[day]
		if not cached then
			cached = draw(config.daily, config.dailyCount, day * 2 + 1)
			dailyCache[day] = cached
		end
		return cached
	end

	function rules.weeklyFor(week: number): { Quest }
		local cached = weeklyCache[week]
		if not cached then
			cached = draw(config.weekly, config.weeklyCount, week * 2)
			weeklyCache[week] = cached
		end
		return cached
	end

	rules.weekOf = weekOf

	function rules.history(): { Quest }
		return config.history
	end

	function rules.historyShown(): number
		return config.historyShown
	end

	function rules.flushEvery(): number
		return config.flushEvery
	end

	function rules.find(id: string): (Quest?, string?)
		return byId[id], kinds[id]
	end

	function rules.statOf(data: any, stat: string): number
		local reader = STAT_READERS[stat]
		assert(reader, `Quests: unknown stat {tostring(stat)}`)
		return reader(data)
	end

	function rules.renew(section: any, day: number, week: number)
		if section.day ~= day then
			section.day = day
			section.daily = {}
			section.dailyClaimed = {}
		end
		if section.week ~= week then
			section.week = week
			section.weekly = {}
			section.weeklyClaimed = {}
		end
	end

	function rules.openHistory(data: any): { Quest }
		local open: { Quest } = {}
		local claimed = if type(data.quests) == "table" then data.quests.history else nil
		for _, quest in config.history do
			if not (type(claimed) == "table" and claimed[quest.id]) then
				table.insert(open, quest)
				if #open >= config.historyShown then
					break
				end
			end
		end
		return open
	end

	return table.freeze(rules) :: any
end

Quests.default = Quests.new(Balance.quests)

return table.freeze(Quests)
