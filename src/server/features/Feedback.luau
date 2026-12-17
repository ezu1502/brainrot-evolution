--!strict
--[[
	The FEEDBACK totem on the server (Phase 10, spec section 19, decided
	2026-12-17). The client only asks; the server checks and decides:

	  send(player, text)   a message to the developer: cleaned and checked
	                       (shared rules Feedback: size and words), one a UTC
	                       day. It is STORED first (the developer's store,
	                       keyed by day and UserId); only then the day is
	                       marked and the reward given (Balance.feedback,
	                       a potion), in one data change. Answers the client
	                       (FeedbackResult { status = "ok" | "short" | "long"
	                       | "words" | "today" | "busy" | "error" }) and, for
	                       the potion, PotionGranted.

	Nothing a player writes is ever shown to other players. A better reward
	for useful feedback comes in a later phase.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  store       { save(player, day, text) -> boolean }   may yield
	  now         () -> number   unix seconds
	  rules       Feedback rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Feedback = require(ReplicatedStorage.Shared.rules.Feedback)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read store: {
		read save: (player: Player, day: number, text: string) -> boolean,
	},
	read now: () -> number,
	read rules: Feedback.Rules?,
}

local FeedbackFeature = {}

function FeedbackFeature.new(dependencies: Dependencies)
	local rules = dependencies.rules or Feedback.default
	local playerData = dependencies.playerData
	-- Players whose message is being stored (one at a time each).
	local busy: { [Player]: boolean } = {}

	local feature = {}

	local function answer(player: Player, status: string)
		dependencies.net.send("FeedbackResult", player, { status = status })
	end

	function feature.send(player: Player, text: unknown): string
		if busy[player] then
			return "busy"
		end
		local data = playerData.get(player)
		if data == nil or type(text) ~= "string" then
			return "error"
		end
		local cleaned = rules.clean(text)
		local problem = rules.problem(cleaned)
		if problem then
			answer(player, problem)
			return problem
		end
		local today = rules.dayOf(dependencies.now())
		if not rules.canSend(Stats.feedbackLastOf(data), today) then
			answer(player, "today")
			return "today"
		end
		busy[player] = true
		local ok, stored = pcall(dependencies.store.save, player, today, cleaned)
		busy[player] = nil
		if not ok or stored ~= true then
			answer(player, "error")
			return "error"
		end
		local reward = rules.reward()
		local given = playerData.update(player, function(draft: any)
			-- Checked again: another server cannot have the player, but a
			-- second message may have been stored while this one waited.
			assert(rules.canSend(Stats.feedbackLastOf(draft), today), "already sent today")
			Stats.setFeedbackLast(draft, today)
			Stats.giveReward(draft, reward)
		end, Stats.FEEDBACK_GIVE_SECTIONS)
		-- Stored but not rewarded (data not ready): the message still counts.
		answer(player, "ok")
		if given then
			local after = playerData.get(player)
			for _, potion in reward.potions or {} do
				dependencies.net.send("PotionGranted", player, {
					kind = potion.kind,
					seconds = potion.seconds,
					left = if after then Stats.potionSecondsOf(after, potion.kind) else potion.seconds,
				})
			end
		end
		return "ok"
	end

	function feature.init()
		dependencies.net.on("SendFeedback", function(player: Player, text: string)
			feature.send(player, text)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(FeedbackFeature)
