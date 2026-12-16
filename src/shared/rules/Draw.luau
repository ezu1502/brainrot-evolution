--!strict
--[[
	Random draws with rarities and Luck (Phase 7): what comes out of an egg
	or a title roll. Pure and shared: the server draws, the client shows the
	same chances.

	An entry is { id, rarity, chance }: its base chance in % (the entries of
	one draw add up to 100). With a Luck of L (1 = none):

	  1. each entry of a "lucky" rarity (Balance.rarities: all but Common and
	     Secret) has its chance multiplied by L; the others keep theirs;
	  2. the rarest rarities are served first: Secret, then Mythic, Legendary,
	     Epic, Rare, each getting at most what is left of 100%. So if Legendary
	     and Epic together pass 100%, Epic is the one cut (decided 2026-12-11);
	  3. the first rarity (Common) takes whatever is left, possibly 0%.

	Entries of the same rarity keep their proportions. The result always adds
	up to 100.

	  Draw.rarities() -> { string }            Common first, Secret last
	  Draw.sellFactor(rarity) -> number
	  Draw.validate(entries) -> string?
	  Draw.chances(entries, luck) -> { { id, rarity, chance } }  same order
	  Draw.pick(chances, roll) -> string       roll in [0, 1): the id drawn
	  Draw.visible(chances) -> { ... }         without the secret ones, for
	                                           screens (Secret is a secret)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)

export type Entry = { id: string, rarity: string, chance: number }

local Draw = {}

local ORDER: { string } = {}
local RANK: { [string]: number } = {}
local LUCKY: { [string]: boolean } = {}
local SELL: { [string]: number } = {}
for index, row in Balance.rarities do
	table.insert(ORDER, row.id)
	RANK[row.id] = index
	LUCKY[row.id] = row.lucky
	SELL[row.id] = row.sellFactor
end
table.freeze(ORDER)

local SECRET = "secret"
local TOLERANCE = 1e-6

function Draw.rarities(): { string }
	return ORDER
end

function Draw.sellFactor(rarity: string): number
	local factor = SELL[rarity]
	assert(factor, `Draw: unknown rarity {tostring(rarity)}`)
	return factor
end

-- Returns nil if the entries are a valid draw, otherwise the reason.
-- fixed: chances no Luck changes (paid eggs), so no Common is needed.
function Draw.validate(entries: unknown, fixed: boolean?): string?
	if type(entries) ~= "table" or #(entries :: { any }) == 0 then
		return "a draw needs entries"
	end
	local total = 0
	local seen: { [string]: boolean } = {}
	local hasFirst = false
	for index, entry in entries :: { any } do
		if type(entry) ~= "table" or type(entry.id) ~= "string" or entry.id == "" then
			return `entry {index}: id must be a text`
		end
		if seen[entry.id] then
			return `entry {entry.id} is listed twice`
		end
		seen[entry.id] = true
		if RANK[entry.rarity] == nil then
			return `entry {entry.id}: unknown rarity {tostring(entry.rarity)}`
		end
		if type(entry.chance) ~= "number" or entry.chance ~= entry.chance or entry.chance <= 0 or entry.chance > 100 then
			return `entry {entry.id}: chance must be a number in (0, 100]`
		end
		if RANK[entry.rarity] == 1 then
			hasFirst = true
		end
		total += entry.chance
	end
	if math.abs(total - 100) > TOLERANCE then
		return `the chances add up to {total}, not 100`
	end
	if not hasFirst and not fixed then
		return `a draw needs at least one {ORDER[1]} entry (it takes what is left)`
	end
	return nil
end

function Draw.chances(entries: { Entry }, luck: number): { Entry }
	local problem = Draw.validate(entries)
	if problem then
		error(`Draw.chances: {problem}`, 2)
	end
	assert(type(luck) == "number" and luck >= 1 and luck < math.huge, "Draw.chances: luck must be a finite number >= 1")

	-- What each rarity asks for, after Luck.
	local asked: { [string]: number } = {}
	for _, entry in entries do
		local wanted = if LUCKY[entry.rarity] then entry.chance * luck else entry.chance
		asked[entry.rarity] = (asked[entry.rarity] or 0) + wanted
	end
	-- The rarest first; the first rarity takes the rest.
	local granted: { [string]: number } = {}
	local left = 100
	for rank = #ORDER, 2, -1 do
		local rarity = ORDER[rank]
		local want = asked[rarity]
		if want then
			local got = math.min(want, left)
			granted[rarity] = got
			left -= got
		end
	end
	granted[ORDER[1]] = left

	-- Each entry keeps its share inside its rarity.
	local result: { Entry } = {}
	for _, entry in entries do
		local wanted = if LUCKY[entry.rarity] then entry.chance * luck else entry.chance
		local share = if asked[entry.rarity] > 0 then wanted / asked[entry.rarity] else 0
		table.insert(result, { id = entry.id, rarity = entry.rarity, chance = granted[entry.rarity] * share })
	end
	return result
end

-- The id a roll in [0, 1) lands on.
function Draw.pick(chances: { Entry }, roll: number): string
	assert(type(roll) == "number" and roll >= 0 and roll < 1, "Draw.pick: roll must be in [0, 1)")
	local point = roll * 100
	local reached = 0
	local last: string? = nil
	for _, entry in chances do
		if entry.chance > 0 then
			reached += entry.chance
			last = entry.id
			if point < reached then
				return entry.id
			end
		end
	end
	-- Rounding at the very top lands on the last possible entry.
	assert(last, "Draw.pick: no entry can be drawn")
	return last
end

-- The chances a screen may show: Secret ones stay secret.
function Draw.visible(chances: { Entry }): { Entry }
	local result = {}
	for _, entry in chances do
		if entry.rarity ~= SECRET then
			table.insert(result, entry)
		end
	end
	return result
end

return table.freeze(Draw)
