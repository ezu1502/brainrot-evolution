--!strict
--[[
	Quests on the server (Phase 8, decided 2026-12-14/15).

	  count(player, counter, amount)   something counted happened: it adds
	                                   to the day's and the week's quests on
	                                   that counter (saved every flushEvery
	                                   seconds, in one change of `quests`)
	  observe(name, player, payload)   reads the game's messages to the
	                                   player and counts what they say
	                                   happened (Net.onOutbound), plus the
	                                   player's own clicks (Click)
	  claim(player, id)                a quest done and not claimed: gives
	                                   its reward (RewardClaimed, source
	                                   "quest"; PotionGranted)

	Daily and weekly quests are the same for everyone (drawn by the date);
	a new day or week starts their progress over. History quests read the
	data and are claimed in order (only the next few are open).

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  now         () -> number            unix seconds (UTC)
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))
	  rules       Quests rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Quests = require(ReplicatedStorage.Shared.rules.Quests)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read now: () -> number,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read rules: Quests.Rules?,
}

local Questing = {}

-- What each message to the player counts: (counter, amount) or nil.
function Questing.countsOf(name: string, payload: any): (string?, number)
	if type(payload) ~= "table" then
		return nil, 0
	end
	if name == "EnemiesHit" then
		local defeated = 0
		for _, hit in payload.hits or {} do
			if type(hit) == "table" and hit.health == 0 then
				defeated += 1
			end
		end
		return if defeated > 0 then "enemies" else nil, defeated
	elseif name == "StageCleared" then
		return "stages", 1
	elseif name == "BossDefeated" then
		return "bosses", 1
	elseif name == "TrophiesCollected" then
		return "padRewards", 1
	elseif name == "PetHatched" then
		local count = if type(payload.pets) == "table" then #payload.pets else 0
		return if count > 0 then "eggs" else nil, count
	elseif name == "TitleRolled" then
		return "titleRolls", 1
	elseif name == "PetFused" then
		return "fusions", 1
	elseif name == "RewardClaimed" then
		-- A playtime timer (not the login, not a quest).
		local source = payload.source
		local isTimer = type(source) == "string" and source ~= "login" and source ~= "quest"
		return if isTimer then "playtime" else nil, 1
	end
	return nil, 0
end

function Questing.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("quests", warn)
	local rules = dependencies.rules or Quests.default
	local rewardRules = Rewards.default
	local playerData = dependencies.playerData

	-- Counts not saved yet, by player and counter.
	local pending: { [Player]: { [string]: number } } = {}

	local function today(): (number, number)
		local day = rewardRules.dayOf(dependencies.now())
		return day, rules.weekOf(day)
	end

	local feature = {}

	function feature.count(player: Player, counter: string, amount: number)
		if not (Quests.COUNTERS :: any)[counter] or type(amount) ~= "number" or amount <= 0 then
			return
		end
		local mine = pending[player]
		if not mine then
			mine = {}
			pending[player] = mine
		end
		mine[counter] = (mine[counter] or 0) + amount
	end

	function feature.observe(name: string, player: Player, payload: unknown)
		local counter, amount = Questing.countsOf(name, payload)
		if counter then
			feature.count(player, counter, amount)
		end
	end

	-- Adds `counts` to the open daily and weekly quests of (a draft of) data.
	local function apply(draft: any, counts: { [string]: number })
		local day, week = today()
		rules.renew(draft.quests, day, week)
		for _, entry in { { rules.dailyFor(day), "daily", "dailyClaimed" }, { rules.weeklyFor(week), "weekly", "weeklyClaimed" } } do
			local list, progressKey, claimedKey = entry[1] :: { Quests.Quest }, entry[2] :: string, entry[3] :: string
			for _, quest in list do
				local add = counts[quest.counter :: string]
				if add and not draft.quests[claimedKey][quest.id] then
					local have = draft.quests[progressKey][quest.id] or 0
					draft.quests[progressKey][quest.id] = math.min(quest.goal, math.floor(have + add))
				end
			end
		end
	end

	local function flushPlayer(player: Player)
		local counts = pending[player]
		pending[player] = nil
		if counts and playerData.get(player) ~= nil then
			playerData.update(player, function(draft: any)
				apply(draft, counts)
			end, Stats.QUEST_SECTIONS)
		end
	end

	function feature.flush()
		for player in pending do
			guard.run(player, function()
				flushPlayer(player)
			end)
		end
	end

	-- Whether quest `id` is open, done and not claimed in that data.
	local function claimable(data: any, quest: Quests.Quest, kind: string): boolean
		local quests = data.quests
		if kind == "history" then
			if quests.history[quest.id] then
				return false
			end
			local open = false
			for _, entry in rules.openHistory(data) do
				if entry.id == quest.id then
					open = true
				end
			end
			return open and rules.statOf(data, quest.stat :: string) >= quest.goal
		end
		local day, week = today()
		local list = if kind == "daily" then rules.dailyFor(day) else rules.weeklyFor(week)
		local current = if kind == "daily" then quests.day == day else quests.week == week
		if not current then
			return false
		end
		local listed = false
		for _, entry in list do
			if entry.id == quest.id then
				listed = true
			end
		end
		local progress: number = (if kind == "daily" then quests.daily[quest.id] else quests.weekly[quest.id]) or 0
		local claimed = if kind == "daily" then quests.dailyClaimed[quest.id] else quests.weeklyClaimed[quest.id]
		return listed and not claimed and progress >= quest.goal
	end

	function feature.claim(player: Player, id: string): boolean
		local quest, kind = rules.find(if type(id) == "string" then id else "")
		local data = playerData.get(player)
		if quest == nil or kind == nil or data == nil then
			return false
		end
		flushPlayer(player) -- counts still waiting go in first
		data = playerData.get(player)
		if data == nil or not claimable(data, quest, kind) then
			return false
		end
		local given = quest :: Quests.Quest
		local trophies = BigNum.ZERO
		local potions: { { kind: string, seconds: number, left: number } } = {}
		local done = playerData.update(player, function(draft: any)
			table.clear(potions)
			assert(claimable(draft, given, kind :: string), "not claimable")
			local key = if kind == "daily" then "dailyClaimed" elseif kind == "weekly" then "weeklyClaimed" else "history"
			draft.quests[key][given.id] = true
			trophies = Stats.giveReward(draft, given.reward)
			for _, potion in given.reward.potions or {} do
				table.insert(potions, { kind = potion.kind, seconds = potion.seconds, left = Stats.potionSecondsOf(draft, potion.kind) })
			end
		end, Stats.QUEST_GIVE_SECTIONS)
		if not done then
			return false
		end
		dependencies.net.send("RewardClaimed", player, { source = "quest", quest = given.id, trophies = trophies, potions = given.reward.potions or {} })
		for _, potion in potions do
			dependencies.net.send("PotionGranted", player, potion)
		end
		return true
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			if waited >= rules.flushEvery() then
				waited = 0
				feature.flush()
			end
		end)
		dependencies.onPlayerLeft(function(player: Player)
			flushPlayer(player) -- what was counted last is kept
		end)
		dependencies.net.on("ClaimQuest", function(player: Player, id: string)
			feature.claim(player, id)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Questing)
