--!strict
--[[
	The daily login and the playtime rewards (Phase 8, decided 2026-12-14).
	Pure and shared: the server decides with it, the client shows the same.
	The rows are in Balance.rewards.

	  Rewards.default                   from Balance.rewards
	  Rewards.new(config, stages?) / Rewards.validate(config)
	  Rewards.validateReward(reward) -> string?   (also for quests, codes)

	  rules.loginDays() -> number       7
	  rules.loginReward(day) -> Reward
	  rules.timers() -> { Timer }       { id, every, reward }, in order
	  rules.timer(id) -> Timer?
	  rules.afkAfter() / rules.afkSpeed() / rules.tickEvery()
	  rules.trophiesOf(reward, bestStage) -> BigNum   the reward's Trophies
	  rules.dayOf(unixSeconds) -> number   the UTC day number
	  rules.login(section, today) -> Login   what the daily login offers:
	      { day, claimed, nextAt }: the day of the cycle to claim today (or
	      claimed today), and when the next day starts (unix seconds). A
	      missed day starts the cycle over at day 1.
	  rules.claimLogin(section, today) -> day?   marks today claimed in (a
	      draft of) the section and returns the day of the cycle, nil if
	      already claimed today
	  rules.canRestore(section, today) -> boolean   a streak was lost (a day
	      missed after day 1): Restore Streak (Robux, Phase 9) can bring it
	      back
	  rules.restore(section, today)     the streak goes on as if yesterday
	      was claimed
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Potions = require(script.Parent.Potions)
local Stages = require(script.Parent.Stages)

export type Potion = { kind: string, seconds: number }
export type Reward = { trophies: number?, potions: { Potion }? }
export type Timer = { id: string, every: number, reward: Reward }
export type Login = { day: number, claimed: boolean, nextAt: number }

export type Rules = {
	read loginDays: () -> number,
	read loginReward: (day: number) -> Reward,
	read timers: () -> { Timer },
	read timer: (id: string) -> Timer?,
	read afkAfter: () -> number,
	read afkSpeed: () -> number,
	read tickEvery: () -> number,
	read trophiesOf: (reward: Reward, bestStage: number) -> BigNum.BigNum,
	read dayOf: (unixSeconds: number) -> number,
	read login: (section: any, today: number) -> Login,
	read claimLogin: (section: any, today: number) -> number?,
	read canRestore: (section: any, today: number) -> boolean,
	read restore: (section: any, today: number) -> (),
}

local Rewards = {}

local DAY = 86400

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

-- Returns nil if the reward is valid, otherwise the reason.
function Rewards.validateReward(reward: any): string?
	if type(reward) ~= "table" then
		return "a reward must be a table"
	end
	if reward.trophies == nil and reward.potions == nil then
		return "a reward needs trophies or potions"
	end
	if reward.trophies ~= nil and not isPositive(reward.trophies) then
		return "trophies must be a number > 0"
	end
	if reward.potions ~= nil then
		if type(reward.potions) ~= "table" or #reward.potions == 0 then
			return "potions must be a list"
		end
		for _, potion in reward.potions do
			if type(potion) ~= "table" or type(potion.kind) ~= "string" or not Potions.default.has(potion.kind) then
				return `unknown potion {tostring(type(potion) == "table" and potion.kind)}`
			end
			if not isPositive(potion.seconds) then
				return `potion {potion.kind}: seconds must be a number > 0`
			end
		end
	end
	return nil
end

-- Returns nil if the config is valid, otherwise the reason.
function Rewards.validate(config: any): string?
	if type(config) ~= "table" then
		return "rewards must be a table"
	end
	if not isPositive(config.tickEvery) then
		return "tickEvery must be a number > 0"
	end
	local afk = config.afk
	if type(afk) ~= "table" or not isPositive(afk.after) or not isPositive(afk.speed) or afk.speed > 1 then
		return "afk needs after > 0 and a speed in (0, 1]"
	end
	if type(config.login) ~= "table" or #config.login == 0 then
		return "login must list the days"
	end
	for day, reward in config.login do
		local problem = Rewards.validateReward(reward)
		if problem then
			return `login day {day}: {problem}`
		end
	end
	if type(config.timers) ~= "table" or #config.timers == 0 then
		return "timers must be a list"
	end
	local seen: { [string]: boolean } = {}
	for index, timer in config.timers do
		if type(timer) ~= "table" or type(timer.id) ~= "string" or not string.match(timer.id, "^[%w_]+$") or #timer.id > 32 then
			return `timer {index}: id must be a short text of letters, digits or _`
		end
		if seen[timer.id] then
			return `timer {timer.id} is listed twice`
		end
		seen[timer.id] = true
		if not isPositive(timer.every) then
			return `timer {timer.id}: every must be a number > 0`
		end
		local problem = Rewards.validateReward(timer.reward)
		if problem then
			return `timer {timer.id}: {problem}`
		end
	end
	return nil
end

function Rewards.new(config: any, stages: Stages.Rules?): Rules
	local problem = Rewards.validate(config)
	if problem then
		error(`Rewards.new: {problem}`, 2)
	end
	local stageRules = stages or Stages.default
	local days: number = #config.login
	local timers: { Timer } = {}
	local byId: { [string]: Timer } = {}
	for _, row in config.timers do
		local timer: Timer = { id = row.id, every = row.every, reward = row.reward }
		table.insert(timers, timer)
		byId[row.id] = timer
	end

	local function dayOf(unixSeconds: number): number
		return math.floor(unixSeconds / DAY)
	end

	-- The section's numbers, read safely: next day of the cycle (1..days)
	-- and the UTC day last claimed (-1: never).
	local function read(section: any): (number, number)
		local login = if type(section) == "table" then section.login else nil
		local nextDay = if type(login) == "table" and type(login.next) == "number" then login.next else 1
		local last = if type(login) == "table" and type(login.last) == "number" then login.last else -1
		if nextDay < 1 or nextDay > days or nextDay % 1 ~= 0 then
			nextDay = 1
		end
		return nextDay, last
	end

	return table.freeze({
		loginDays = function(): number
			return days
		end,
		loginReward = function(day: number): Reward
			local reward = config.login[day]
			assert(reward, `Rewards: no login day {tostring(day)}`)
			return reward
		end,
		timers = function(): { Timer }
			return timers
		end,
		timer = function(id: string): Timer?
			return byId[id]
		end,
		afkAfter = function(): number
			return config.afk.after
		end,
		afkSpeed = function(): number
			return config.afk.speed
		end,
		tickEvery = function(): number
			return config.tickEvery
		end,
		trophiesOf = function(reward: Reward, bestStage: number): BigNum.BigNum
			local times = reward.trophies
			if times == nil then
				return BigNum.ZERO
			end
			local pad = stageRules.rewardOf(math.max(1, bestStage), 1)
			local value = BigNum.mul(pad, BigNum.fromNumber(times))
			local plain = BigNum.toNumber(value)
			if plain < 1e15 then
				return BigNum.fromNumber(math.floor(plain + 1e-9 * plain))
			end
			return value
		end,
		dayOf = dayOf,
		login = function(section: any, today: number): Login
			local nextDay, last = read(section)
			local nextAt = (today + 1) * DAY
			if last == today then
				-- Claimed today: show the day just claimed.
				return { day = (nextDay - 2) % days + 1, claimed = true, nextAt = nextAt }
			end
			local day = if last == today - 1 then nextDay else 1
			return { day = day, claimed = false, nextAt = nextAt }
		end,
		claimLogin = function(section: any, today: number): number?
			local nextDay, last = read(section)
			if last == today then
				return nil
			end
			local day = if last == today - 1 then nextDay else 1
			section.login = { next = day % days + 1, last = today }
			return day
		end,
		canRestore = function(section: any, today: number): boolean
			local nextDay, last = read(section)
			return last >= 0 and last < today - 1 and nextDay > 1
		end,
		restore = function(section: any, today: number)
			local nextDay = read(section)
			section.login = { next = nextDay, last = today - 1 }
		end,
	})
end

Rewards.default = Rewards.new(Balance.rewards)

return table.freeze(Rewards)
