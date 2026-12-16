--!strict
--[[
	What the REWARDS panel shows (Phase 8, board 23), from the player's data.
	Pure, so it is tested without a screen.

	The server counts the timers every few seconds; in between the client
	runs them on from the last data it got (slower when AFK), so they tick
	every second.

	  RewardsView.screen(data, status, now, elapsed, afk) -> Screen
	      now      unix seconds (the client's clock; the server decides)
	      elapsed  seconds since that data came
	  RewardsView.rewardText(reward, bestStage) -> "1.2K Trophies + Luck Potion 5:00"
	  RewardsView.clock(seconds) -> "4:05" / "1:02:05"
	  RewardsView.waiting(data, now) -> number   rewards waiting for CLAIM
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Day = {
	day: number,
	text: string,
	icon: string?, -- a potion kind, or nil for Trophies
	state: string, -- "claimed", "today" (claimable), "claimedToday", "future"
}

export type Timer = {
	id: string,
	label: string,
	every: number,
	have: number,
	ready: boolean,
	time: string, -- "3:12 / 5:00" or READY
	reward: string,
}

export type Screen = {
	days: { Day },
	day: number, -- the day of the cycle offered (or claimed) today
	canClaimLogin: boolean,
	nextIn: number, -- seconds until the next day
	timers: { Timer },
	afk: boolean,
	waiting: number,
	-- A lost streak that Restore Streak (Robux, Phase 9) can bring back: the
	-- day it would go on at, and the credits kept for it. nil: none lost.
	restore: { day: number, credits: number }?,
}

local TEXT = Labels.rewards
local rules = Rewards.default

local RewardsView = {}

function RewardsView.clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	local hours = whole // 3600
	local minutes = (whole % 3600) // 60
	local rest = whole % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

function RewardsView.rewardText(reward: Rewards.Reward, bestStage: number): string
	local parts = {}
	if reward.trophies then
		table.insert(parts, string.format(TEXT.trophies, NumberFormat.short(rules.trophiesOf(reward, bestStage))))
	end
	for _, potion in reward.potions or {} do
		local name = (Labels.potions.names :: { [string]: string })[potion.kind] or potion.kind
		table.insert(parts, string.format(TEXT.potion, name, RewardsView.clock(potion.seconds)))
	end
	return table.concat(parts, TEXT.join)
end

local function iconOf(reward: Rewards.Reward): string?
	if reward.trophies then
		return nil
	end
	local potions = reward.potions
	return if potions and potions[1] then potions[1].kind else nil
end

function RewardsView.waiting(data: any, now: number): number
	local count = 0
	if not rules.login(data.rewards, rules.dayOf(now)).claimed then
		count += 1
	end
	for _, timer in rules.timers() do
		if Stats.rewardTimerOf(data, timer.id) >= timer.every then
			count += 1
		end
	end
	return count
end

function RewardsView.screen(data: any, status: string?, now: number, elapsed: number, afk: boolean): Screen
	local best = Stats.highestStageClearedOf(data)
	local today = rules.dayOf(now)
	local offer = rules.login(data.rewards, today)
	local days: { Day } = {}
	for day = 1, rules.loginDays() do
		local reward = rules.loginReward(day)
		local state
		if day < offer.day then
			state = "claimed"
		elseif day == offer.day then
			state = if offer.claimed then "claimedToday" else "today"
		else
			state = "future"
		end
		table.insert(days, { day = day, text = RewardsView.rewardText(reward, best), icon = iconOf(reward), state = state })
	end

	local speed = if afk then rules.afkSpeed() else 1
	local timers: { Timer } = {}
	for _, timer in rules.timers() do
		local saved = Stats.rewardTimerOf(data, timer.id)
		local have = if saved >= timer.every then saved else math.min(timer.every, saved + math.max(0, elapsed) * speed)
		local ready = saved >= timer.every
		table.insert(timers, {
			id = timer.id,
			label = (TEXT.timers :: { [string]: string })[timer.id] or timer.id,
			every = timer.every,
			have = have,
			ready = ready,
			time = if ready then TEXT.ready else string.format(TEXT.progress, RewardsView.clock(have), RewardsView.clock(timer.every)),
			reward = RewardsView.rewardText(timer.reward, best),
		})
	end

	local restore = nil
	if rules.canRestore(data.rewards, today) then
		local login = data.rewards.login
		restore = { day = login.next, credits = Stats.creditsOf(data, "restoreStreak") }
	end
	return {
		restore = restore,
		days = days,
		day = offer.day,
		canClaimLogin = status == "ready" and not offer.claimed,
		nextIn = math.max(0, offer.nextAt - now),
		timers = timers,
		afk = afk,
		waiting = RewardsView.waiting(data, now),
	}
end

return table.freeze(RewardsView)
