--!strict
--[[
	The daily login and the playtime rewards on the server (Phase 8, decided
	2026-12-14). The client only asks to claim; the server checks and gives:

	  claimLogin(player)       today's day of the 7-day cycle, once per UTC
	                           day; a missed day starts over at day 1
	  claimTimer(player, id)   a playtime timer that is ready; it starts again
	                           from 0 (a ready timer waits for the CLAIM)
	  restoreStreak(player)    a lost streak back (Restore Streak, Robux,
	                           Phase 9): only when one was lost, taking one
	                           "restoreStreak" credit in the same change
	  noteAction(player)       the player did something of their own (any
	                           message from their client, or walking): not
	                           AFK

	Every Balance.rewards.tickEvery seconds the timers of every player in the
	server run on (only the `rewards` section changes): at full speed, or at
	afk.speed when the player has done nothing for afk.after seconds (the
	auto-clicker is not an action). A player who walks is acting. Offline
	time never counts; the time run is saved.

	A reward's Trophies come from the player's best Stage cleared; its
	potions are given at once (PotionGranted, as the game gives them).
	RewardClaimed { source, trophies, potions } tells the client.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  players     () -> { Player }
	  positionOf  (player) -> Vector3?
	  clock       () -> number            seconds, for AFK
	  now         () -> number            unix seconds (UTC), for the day
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))
	  setAfk      (player, afk) -> ()     publishes whether they are AFK
	  rules       Rewards rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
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
	read players: () -> { Player },
	read positionOf: (player: Player) -> Vector3?,
	read clock: () -> number,
	read now: () -> number,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read setAfk: (player: Player, afk: boolean) -> (),
	read rules: Rewards.Rules?,
}

local Rewarding = {}

-- How far (studs) a player must move between two counts to be acting.
Rewarding.MOVED = 1

function Rewarding.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("playtime rewards", warn)
	local rules = dependencies.rules or Rewards.default
	local playerData = dependencies.playerData

	local lastAction: { [Player]: number } = {}
	local lastPosition: { [Player]: Vector3 } = {}
	local afkShown: { [Player]: boolean } = {}

	local feature = {}

	function feature.noteAction(player: Player)
		lastAction[player] = dependencies.clock()
	end

	function feature.isAfk(player: Player): boolean
		local last = lastAction[player]
		if last == nil then
			lastAction[player] = dependencies.clock() -- first seen: acting
			return false
		end
		return dependencies.clock() - last >= rules.afkAfter()
	end

	-- Gives the reward in an update that also changes `extra` (the claim's
	-- own state); tells the client. Returns whether it was given.
	local function give(player: Player, source: string, reward: Rewards.Reward, extra: (draft: any) -> boolean): boolean
		local trophies = BigNum.ZERO
		local potions: { { kind: string, seconds: number, left: number } } = {}
		local done = playerData.update(player, function(draft: any)
			table.clear(potions)
			assert(extra(draft), "nothing to claim")
			trophies = Stats.giveReward(draft, reward)
			for _, potion in reward.potions or {} do
				table.insert(potions, { kind = potion.kind, seconds = potion.seconds, left = Stats.potionSecondsOf(draft, potion.kind) })
			end
		end, Stats.REWARD_GIVE_SECTIONS)
		if not done then
			return false
		end
		dependencies.net.send("RewardClaimed", player, { source = source, trophies = trophies, potions = reward.potions or {} })
		for _, potion in potions do
			dependencies.net.send("PotionGranted", player, potion)
		end
		return true
	end

	function feature.claimLogin(player: Player): boolean
		local data = playerData.get(player)
		if data == nil then
			return false
		end
		local today = rules.dayOf(dependencies.now())
		local offer = rules.login(data.rewards, today)
		if offer.claimed then
			return false
		end
		return give(player, "login", rules.loginReward(offer.day), function(draft: any): boolean
			return rules.claimLogin(draft.rewards, today) == offer.day
		end)
	end

	function feature.claimTimer(player: Player, id: string): boolean
		local timer = if type(id) == "string" then rules.timer(id) else nil
		local data = playerData.get(player)
		if timer == nil or data == nil or Stats.rewardTimerOf(data, timer.id) < timer.every then
			return false
		end
		local every = timer.every
		return give(player, timer.id, timer.reward, function(draft: any): boolean
			if Stats.rewardTimerOf(draft, timer.id) < every then
				return false
			end
			draft.rewards.timers[timer.id] = 0
			return true
		end)
	end

	function feature.restoreStreak(player: Player): boolean
		local data = playerData.get(player)
		if data == nil then
			return false
		end
		local today = rules.dayOf(dependencies.now())
		if not rules.canRestore(data.rewards, today) or Stats.creditsOf(data, "restoreStreak") <= 0 then
			return false
		end
		local ok, done = pcall(playerData.update, player, function(draft: any)
			assert(Stats.useCredit(draft, "restoreStreak"), "no credit")
			rules.restore(draft.rewards, today)
		end, { "rewards", "purchases" })
		return ok and done == true
	end

	-- Runs every player's timers on by `seconds` of play.
	function feature.count(seconds: number)
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data then
					local position = dependencies.positionOf(player)
					local previous = lastPosition[player]
					if position and previous and (position - previous).Magnitude >= Rewarding.MOVED then
						feature.noteAction(player)
					end
					if position then
						lastPosition[player] = position
					end
					local afk = feature.isAfk(player)
					if afkShown[player] ~= afk then
						afkShown[player] = afk
						dependencies.setAfk(player, afk)
					end
					local run = seconds * (if afk then rules.afkSpeed() else 1)
					local anyRunning = false
					for _, timer in rules.timers() do
						if Stats.rewardTimerOf(data, timer.id) < timer.every then
							anyRunning = true
						end
					end
					if anyRunning then
						playerData.update(player, function(draft: any)
							for _, timer in rules.timers() do
								local have = Stats.rewardTimerOf(draft, timer.id)
								if have < timer.every then
									draft.rewards.timers[timer.id] = math.min(timer.every, have + run)
								end
							end
						end, Stats.REWARD_SECTIONS)
					end
				end
			end)
		end
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			local every = rules.tickEvery()
			if waited >= every then
				waited -= every
				feature.count(every)
			end
		end)
		dependencies.onPlayerLeft(function(player: Player)
			lastAction[player] = nil
			lastPosition[player] = nil
			afkShown[player] = nil
		end)
		dependencies.net.on("ClaimLogin", function(player: Player)
			feature.claimLogin(player)
		end)
		dependencies.net.on("ClaimPlaytime", function(player: Player, id: string)
			feature.claimTimer(player, id)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Rewarding)
