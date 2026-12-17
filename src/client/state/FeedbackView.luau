--!strict
--[[
	What the FEEDBACK window shows (Phase 10, board 29), from the player's
	data, the text typed and the server's last answer. Pure, so it is tested
	without a screen.

	  FeedbackView.screen(data, now, text, answer?) -> Screen
	      now     unix seconds (the client's clock; the server decides)
	      answer  the last FeedbackResult status ("sending" while waiting)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Feedback = require(ReplicatedStorage.Shared.rules.Feedback)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local RewardsView = require(script.Parent.RewardsView)

export type Screen = {
	sent: boolean, -- already sent today: the thanks and the wait
	again: string, -- "Come back in 14:22:05"
	count: string, -- "86 / 500"
	minimum: string,
	reward: string, -- "Once a day: Luck Potion 10:00"
	got: string,
	canSend: boolean,
	sending: boolean,
	status: string?, -- a problem to show, or nil
}

local FeedbackView = {}

local rules = Feedback.default

function FeedbackView.screen(data: any, now: number, text: string, answer: string?): Screen
	local today = rules.dayOf(now)
	local sent = data ~= nil and not rules.canSend(Stats.feedbackLastOf(data), today)
	local cleaned = rules.clean(text)
	local length = utf8.len(cleaned) or #cleaned
	local rewardText = RewardsView.rewardText(rules.reward(), if data then Stats.highestStageClearedOf(data) else 0)
	local sending = answer == "sending"
	local status: string? = nil
	if answer and answer ~= "ok" and answer ~= "sending" and not sent then
		status = (Labels.feedback.status :: { [string]: string })[answer] or Labels.feedback.status.error
	end
	return {
		sent = sent,
		again = string.format(Labels.feedback.again, RewardsView.clock(rules.nextIn(now))),
		count = string.format(Labels.feedback.count, length, rules.maxLength()),
		minimum = string.format(Labels.feedback.minimum, rules.minLength()),
		reward = string.format(Labels.feedback.reward, rewardText),
		got = string.format(Labels.feedback.got, rewardText),
		canSend = data ~= nil and not sent and not sending and rules.problem(cleaned) == nil,
		sending = sending,
		status = status,
	}
end

return table.freeze(FeedbackView)
