--!strict
--[[
	The FEEDBACK totem (Phase 10, spec section 19, decided 2026-12-17): a
	message to the developer, one a UTC day, rewarded with a fixed potion.
	Pure and shared: the server decides with it, the client shows the same
	checks before sending. The numbers are in Balance.feedback.

	  Feedback.default                  from Balance.feedback
	  Feedback.new(config) / Feedback.validate(config)

	  rules.clean(text) -> string       trimmed, runs of spaces and blank
	                                    lines made single
	  rules.problem(text) -> string?    nil when it may be sent, else
	                                    "short", "long" or "words" (of the
	                                    cleaned text)
	  rules.dayOf(unix) -> number       the UTC day
	  rules.canSend(last, today) -> boolean   one a day (last: the day of the
	                                    last one sent, -1: never)
	  rules.nextIn(now) -> number       seconds until the next UTC day
	  rules.reward() -> Rewards.Reward
	  rules.minLength() / maxLength() -> number
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rewards = require(script.Parent.Rewards)

export type Rules = {
	read clean: (text: string) -> string,
	read problem: (text: string) -> string?,
	read dayOf: (unix: number) -> number,
	read canSend: (last: number, today: number) -> boolean,
	read nextIn: (now: number) -> number,
	read reward: () -> Rewards.Reward,
	read minLength: () -> number,
	read maxLength: () -> number,
}

local DAY = 86400

local Feedback = {}

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 1 and value < math.huge and value % 1 == 0
end

-- Returns nil if the config is valid, otherwise the reason.
function Feedback.validate(config: any): string?
	if type(config) ~= "table" then
		return "feedback must be a table"
	end
	if not isWhole(config.minLength) or not isWhole(config.maxLength) or config.minLength > config.maxLength then
		return "feedback: minLength and maxLength must be whole numbers, min <= max"
	end
	if not isWhole(config.minWords) then
		return "feedback: minWords must be a whole number >= 1"
	end
	local problem = Rewards.validateReward(config.reward)
	if problem then
		return `feedback reward: {problem}`
	end
	return nil
end

function Feedback.new(config: any): Rules
	local problem = Feedback.validate(config)
	if problem then
		error(`Feedback.new: {problem}`, 2)
	end

	local function clean(text: string): string
		if type(text) ~= "string" then
			return ""
		end
		local lines = {}
		for line in string.gmatch(text .. "\n", "(.-)\r?\n") do
			local tidy = string.gsub(string.gsub(line, "%s+", " "), "^ ", "")
			tidy = string.gsub(tidy, " $", "")
			if tidy ~= "" then
				table.insert(lines, tidy)
			end
		end
		return table.concat(lines, "\n")
	end

	return table.freeze({
		clean = clean,
		problem = function(text: string): string?
			local cleaned = clean(text)
			local length = utf8.len(cleaned) or #cleaned
			if length < config.minLength then
				return "short"
			end
			if length > config.maxLength then
				return "long"
			end
			local words = 0
			for _ in string.gmatch(cleaned, "%w%w+") do
				words += 1
			end
			if words < config.minWords then
				return "words"
			end
			return nil
		end,
		dayOf = function(unix: number): number
			return math.floor(unix / DAY)
		end,
		canSend = function(last: number, today: number): boolean
			return type(last) ~= "number" or last < today
		end,
		nextIn = function(now: number): number
			return DAY - now % DAY
		end,
		reward = function(): Rewards.Reward
			return config.reward
		end,
		minLength = function(): number
			return config.minLength
		end,
		maxLength = function(): number
			return config.maxLength
		end,
	})
end

Feedback.default = Feedback.new(Balance.feedback)

return table.freeze(Feedback)
