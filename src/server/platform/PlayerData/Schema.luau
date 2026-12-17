--!strict
--[[
	Shape of the persisted player data.

	Changing the shape: raise VERSION and add migrations[oldVersion], which
	turns data of that version into the next one. Never edit a migration that
	has already run against real players.

	Version 19 (phase 10):
	  meta.createdAt     Unix time the profile was created
	  meta.sessionCount  sessions opened so far
	  stats.power        the player's Power, a BigNum in its serialized text
	                     form ("0e0" for zero), always whole (version 11). The
	                     Level is derived from it and never stored.
	  stats.bestPower    the highest Power ever reached, BigNum text (version
	                     18): only grows (a Rebirth does not lower it); the
	                     Power ranking.
	  stats.powerCarry   the fraction of the click gains not added yet, in
	                     [0, 1): it joins the next gain (version 11).
	  stats.rebirths     Rebirths done so far, a whole number (version 3).
	  stats.trophies     Trophies owned, a BigNum in text form (version 4).
	  stats.highestStageCleared  the highest Stage ever cleared, 0 for none
	                     (version 4).
	  stats.upgrades     the level of each Upgrade bought, by id (version 5);
	                     an Upgrade never bought is missing (level 0). Kept
	                     after a Rebirth.
	  stats.brainrots    { owned = { [id] = true }, equipped = id? }: the
	                     Brainrots bought and the one equipped (none: the
	                     click's base is 1) (version 6). Kept after a Rebirth.
	  pets               a section of its own (version 7): { owned = { [uid] =
	                     { s = species, t = tier } }, equipped = { uid },
	                     next = the next uid number, seen = { [species] =
	                     true } (version 8: every pet ever had, so eggs show
	                     the others censored) }. Kept after a Rebirth.
	  settings           the player's choices (version 7): { announcements =
	                     whether to see other players' big rolls; music, sfx,
	                     lowDetail (version 16): the Settings switches }.
	  titles             a section of its own (version 9): { owned = { [id] =
	                     true }, equipped = id? }: the titles rolled (each
	                     once) and the one shown. Kept after a Rebirth.
	  trails             a section of its own (version 10): { owned = { [id] =
	                     true }, equipped = id? }: the trails bought and the one
	                     worn. Kept after a Rebirth.
	  potions            a section of its own (version 12): { [kind] = seconds
	                     left }, counted down only while the player plays; a
	                     missing kind is not active. Kept after a Rebirth.
	  rewards            a section of its own (version 13): { login = { next =
	                     the day of the 7-day cycle to claim next, last = the
	                     UTC day number last claimed (-1: never) }, timers = {
	                     [id] = seconds the playtime timer has run } }.
	  quests             a section of its own (version 14): { day, week = the
	                     UTC day / week the progress belongs to (-1: none),
	                     daily, weekly = { [id] = count }, dailyClaimed,
	                     weeklyClaimed, history = { [id] = true } }.
	  codes              a section of its own (version 15): { redeemed = {
	                     [code] = true } }, the codes this player has used.
	  purchases          a section of its own (version 17): { receipts = {
	                     [purchaseId] = unix time } }, the Robux purchases
	                     already given (the newest ones), so a purchase Roblox
	                     sends again is never given twice; credits = { [key]
	                     = count } (optional, Phase 9 step 3): products bought
	                     but not used yet (a Revive bought after leaving the
	                     "You Died!" screen waits for the next death);
	                     robuxSpent (version 18): the Robux spent in the
	                     game, a whole number (the Robux Spent ranking).
	  feedback           a section of its own (version 19): { last = the UTC
	                     day of the last message sent at the FEEDBACK totem
	                     (-1: never) }: one a day, with its reward.

	The top level holds SECTIONS under text keys (tables like meta and stats;
	a plain value counts as a section too). An update declares which sections
	it may change (PlayerSessions), and the client is sent only the sections
	that changed: keep what changes all the time (stats) apart from big
	collections, each in its own section.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)

local Schema = {}

Schema.VERSION = 19

local ZERO_TEXT = BigNum.serialize(BigNum.ZERO)

Schema.migrations = {
	-- 1 -> 2: adds Power, starting at zero. Everything else is kept as is.
	[1] = function(data: any): any
		-- Version 1 never had stats: finding them means the record is not what
		-- it claims to be, so refuse it (the record stays untouched).
		assert(data.stats == nil, "version 1 data already has stats")
		data.stats = { power = ZERO_TEXT }
		return data
	end,
	-- 2 -> 3: adds the Rebirth count, starting at zero. Power and the rest are
	-- kept as they are.
	[2] = function(data: any): any
		assert(type(data.stats) == "table", "version 2 data has no stats")
		assert(data.stats.rebirths == nil, "version 2 data already has rebirths")
		data.stats.rebirths = 0
		return data
	end,
	-- 3 -> 4: adds Trophies and Stage progress, both starting at zero.
	[3] = function(data: any): any
		assert(type(data.stats) == "table", "version 3 data has no stats")
		assert(data.stats.trophies == nil, "version 3 data already has trophies")
		assert(data.stats.highestStageCleared == nil, "version 3 data already has highestStageCleared")
		data.stats.trophies = ZERO_TEXT
		data.stats.highestStageCleared = 0
		return data
	end,
	-- 4 -> 5: adds the Upgrades, none bought yet.
	[4] = function(data: any): any
		assert(type(data.stats) == "table", "version 4 data has no stats")
		assert(data.stats.upgrades == nil, "version 4 data already has upgrades")
		data.stats.upgrades = {}
		return data
	end,
	-- 5 -> 6: adds the Brainrots, none owned yet.
	[5] = function(data: any): any
		assert(type(data.stats) == "table", "version 5 data has no stats")
		assert(data.stats.brainrots == nil, "version 5 data already has brainrots")
		data.stats.brainrots = { owned = {} }
		return data
	end,
	-- 6 -> 7: adds the pets (none yet) and the settings (announcements on).
	[6] = function(data: any): any
		assert(data.pets == nil and data.settings == nil, "version 6 data already has pets or settings")
		data.pets = { owned = {}, equipped = {}, next = 1 }
		data.settings = { announcements = true }
		return data
	end,
	-- 7 -> 8: the pets ever had, starting with the ones owned now.
	[7] = function(data: any): any
		assert(type(data.pets) == "table", "version 7 data has no pets")
		assert(data.pets.seen == nil, "version 7 data already has seen pets")
		local seen = {}
		for _, pet in data.pets.owned do
			seen[pet.s] = true
		end
		data.pets.seen = seen
		return data
	end,
	-- 8 -> 9: adds the titles, none owned yet.
	[8] = function(data: any): any
		assert(data.titles == nil, "version 8 data already has titles")
		data.titles = { owned = {} }
		return data
	end,
	-- 9 -> 10: adds the trails, none owned yet.
	[9] = function(data: any): any
		assert(data.trails == nil, "version 9 data already has trails")
		data.trails = { owned = {} }
		return data
	end,
	-- 10 -> 11: the Power becomes whole; its fraction is kept as the carry.
	[10] = function(data: any): any
		assert(type(data.stats) == "table", "version 10 data has no stats")
		assert(data.stats.powerCarry == nil, "version 10 data already has powerCarry")
		local power = BigNum.deserialize(data.stats.power)
		assert(power, "version 10 data has an invalid power")
		local carry = 0
		if power.e < 15 then
			local plain = BigNum.toNumber(power)
			local whole = math.floor(plain + 1e-9)
			carry = math.clamp(plain - whole, 0, 0.999999)
			data.stats.power = BigNum.serialize(BigNum.fromNumber(whole))
		end
		data.stats.powerCarry = carry
		return data
	end,
	-- 11 -> 12: adds the potions, none active.
	[11] = function(data: any): any
		assert(data.potions == nil, "version 11 data already has potions")
		data.potions = {}
		return data
	end,
	-- 12 -> 13: adds the daily login and the playtime timers, none run yet.
	[12] = function(data: any): any
		assert(data.rewards == nil, "version 12 data already has rewards")
		data.rewards = { login = { next = 1, last = -1 }, timers = {} }
		return data
	end,
	-- 13 -> 14: adds the quests, nothing done yet.
	[13] = function(data: any): any
		assert(data.quests == nil, "version 13 data already has quests")
		data.quests = { day = -1, week = -1, daily = {}, weekly = {}, dailyClaimed = {}, weeklyClaimed = {}, history = {} }
		return data
	end,
	-- 14 -> 15: adds the codes, none redeemed yet.
	[14] = function(data: any): any
		assert(data.codes == nil, "version 14 data already has codes")
		data.codes = { redeemed = {} }
		return data
	end,
	-- 15 -> 16: the Settings switches, at their defaults.
	[15] = function(data: any): any
		assert(type(data.settings) == "table", "version 15 data has no settings")
		assert(data.settings.music == nil, "version 15 data already has music")
		data.settings.music = true
		data.settings.sfx = true
		data.settings.lowDetail = false
		return data
	end,
	-- 16 -> 17: adds the purchases, none yet.
	[16] = function(data: any): any
		assert(data.purchases == nil, "version 16 data already has purchases")
		data.purchases = { receipts = {} }
		return data
	end,
	-- 17 -> 18: the rankings (Phase 10). The best Power starts at the Power
	-- now (the past is not known); nothing spent counted yet.
	[17] = function(data: any): any
		assert(type(data.stats) == "table" and data.stats.bestPower == nil, "version 17 data already has bestPower")
		assert(type(data.purchases) == "table" and data.purchases.robuxSpent == nil, "version 17 data already has robuxSpent")
		data.stats.bestPower = data.stats.power
		data.purchases.robuxSpent = 0
		return data
	end,
	-- 18 -> 19: the FEEDBACK totem (Phase 10), nothing sent yet.
	[18] = function(data: any): any
		assert(data.feedback == nil, "version 18 data already has feedback")
		data.feedback = { last = -1 }
		return data
	end,
} :: { [number]: (data: any) -> any }

-- Only for a player confirmed to have no save.
function Schema.default(now: number): any
	return {
		meta = {
			createdAt = now,
			sessionCount = 0,
		},
		stats = {
			power = ZERO_TEXT,
			bestPower = ZERO_TEXT,
			powerCarry = 0,
			rebirths = 0,
			trophies = ZERO_TEXT,
			highestStageCleared = 0,
			upgrades = {},
			brainrots = { owned = {} },
		},
		pets = { owned = {}, equipped = {}, next = 1, seen = {} },
		settings = { announcements = true, music = true, sfx = true, lowDetail = false },
		titles = { owned = {} },
		trails = { owned = {} },
		potions = {},
		rewards = { login = { next = 1, last = -1 }, timers = {} },
		quests = { day = -1, week = -1, daily = {}, weekly = {}, dailyClaimed = {}, weeklyClaimed = {}, history = {} },
		codes = { redeemed = {} },
		purchases = { receipts = {}, robuxSpent = 0 },
		feedback = { last = -1 },
	}
end

local function isCount(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value % 1 == 0 and value < math.huge
end

-- A DataStore silently drops or rejects other shapes, so refuse them here.
local function findUnstorable(value: unknown, path: string, depth: number): string?
	local kind = type(value)
	if kind == "string" then
		return if utf8.len(value :: string) then nil else `{path} is not valid UTF-8`
	elseif kind == "boolean" then
		return nil
	elseif kind == "number" then
		local n = value :: number
		return if n == n and math.abs(n) < math.huge then nil else `{path} is not finite`
	elseif kind ~= "table" then
		return `{path} has unstorable type {kind}`
	elseif depth > 20 then
		return `{path} is nested too deeply`
	end

	local source = value :: { [any]: any }
	local count, stringKeys = 0, 0
	for key, child in source do
		count += 1
		if type(key) == "string" then
			stringKeys += 1
		elseif type(key) ~= "number" then
			return `{path} has a key of type {type(key)}`
		end
		local problem = findUnstorable(child, `{path}.{tostring(key)}`, depth + 1)
		if problem then
			return problem
		end
	end

	if stringKeys == 0 then
		for index = 1, count do
			if source[index] == nil then
				return `{path} is a sparse array`
			end
		end
	elseif stringKeys ~= count then
		return `{path} mixes string and number keys`
	end
	return nil
end

-- Each section's own rules. A section with no entry here (a later one,
-- such as a collection) is only checked for being storable.
local function validateMeta(meta: any): string?
	if not isCount(meta.createdAt) then
		return "meta.createdAt is invalid"
	end
	if not isCount(meta.sessionCount) then
		return "meta.sessionCount is invalid"
	end
	return nil
end

local function validateStats(stats: any): string?
	-- deserialize accepts only canonical, non-negative BigNum text.
	if BigNum.deserialize(stats.power) == nil then
		return "stats.power is invalid"
	end
	if BigNum.deserialize(stats.bestPower) == nil then
		return "stats.bestPower is invalid"
	end
	local carry = stats.powerCarry
	if type(carry) ~= "number" or carry ~= carry or carry < 0 or carry >= 1 then
		return "stats.powerCarry is invalid"
	end
	if not isCount(stats.rebirths) then
		return "stats.rebirths is invalid"
	end
	if BigNum.deserialize(stats.trophies) == nil then
		return "stats.trophies is invalid"
	end
	if not isCount(stats.highestStageCleared) then
		return "stats.highestStageCleared is invalid"
	end
	if type(stats.upgrades) ~= "table" then
		return "stats.upgrades is missing"
	end
	-- Ids are texts and levels whole numbers; an id no longer in Balance is
	-- kept as it is (harmless), so removing an Upgrade needs no migration.
	for id, level in stats.upgrades do
		if type(id) ~= "string" or not isCount(level) then
			return "stats.upgrades is invalid"
		end
	end
	local brainrots = stats.brainrots
	if type(brainrots) ~= "table" or type(brainrots.owned) ~= "table" then
		return "stats.brainrots is missing"
	end
	-- An id no longer in Balance is kept (harmless); the click then uses the
	-- base 1 if it was the one equipped.
	for id, owned in brainrots.owned do
		if type(id) ~= "string" or owned ~= true then
			return "stats.brainrots.owned is invalid"
		end
	end
	local equipped = brainrots.equipped
	if equipped ~= nil and (type(equipped) ~= "string" or brainrots.owned[equipped] ~= true) then
		return "stats.brainrots.equipped is not owned"
	end
	return nil
end

local function validatePets(pets: any): string?
	if type(pets.owned) ~= "table" or type(pets.equipped) ~= "table" or not isCount(pets.next) or pets.next < 1 then
		return "pets is malformed"
	end
	for uid, pet in pets.owned do
		if type(uid) ~= "string" or type(pet) ~= "table" or type(pet.s) ~= "string" or not isCount(pet.t) or (pet.p ~= nil and pet.p ~= true) then
			return "pets.owned is invalid"
		end
	end
	if type(pets.seen) ~= "table" then
		return "pets.seen is missing"
	end
	for species, flag in pets.seen do
		if type(species) ~= "string" or flag ~= true then
			return "pets.seen is invalid"
		end
	end
	local seen: { [string]: boolean } = {}
	for _, uid in pets.equipped do
		if type(uid) ~= "string" or pets.owned[uid] == nil or seen[uid] then
			return "pets.equipped is invalid"
		end
		seen[uid] = true
	end
	return nil
end

-- A collection of ids owned once each, with at most one equipped (titles,
-- trails). An id no longer in Balance is kept (harmless): it gives nothing.
local function validateOwnedSet(name: string, section: any): string?
	if type(section.owned) ~= "table" then
		return `{name} is malformed`
	end
	for id, owned in section.owned do
		if type(id) ~= "string" or owned ~= true then
			return `{name}.owned is invalid`
		end
	end
	local equipped = section.equipped
	if equipped ~= nil and (type(equipped) ~= "string" or section.owned[equipped] ~= true) then
		return `{name}.equipped is not owned`
	end
	return nil
end

local function validateTitles(titles: any): string?
	return validateOwnedSet("titles", titles)
end

local function validateTrails(trails: any): string?
	return validateOwnedSet("trails", trails)
end

-- Seconds left by kind; a kind no longer in Balance is kept (harmless).
local function validatePotions(potions: any): string?
	for kind, seconds in potions do
		if type(kind) ~= "string" or type(seconds) ~= "number" or seconds ~= seconds or seconds < 0 or seconds == math.huge then
			return "potions is invalid"
		end
	end
	return nil
end

local function validateRewards(rewards: any): string?
	local login = rewards.login
	if type(login) ~= "table" or not isCount(login.next) or login.next < 1 then
		return "rewards.login is invalid"
	end
	if type(login.last) ~= "number" or login.last % 1 ~= 0 or login.last < -1 or login.last == math.huge then
		return "rewards.login is invalid"
	end
	if type(rewards.timers) ~= "table" then
		return "rewards.timers is missing"
	end
	-- A timer no longer in Balance is kept (harmless).
	for id, seconds in rewards.timers do
		if type(id) ~= "string" or type(seconds) ~= "number" or seconds ~= seconds or seconds < 0 or seconds == math.huge then
			return "rewards.timers is invalid"
		end
	end
	return nil
end

local function validateQuests(quests: any): string?
	for _, key in { "day", "week" } do
		local value = quests[key]
		if type(value) ~= "number" or value % 1 ~= 0 or value < -1 or value == math.huge then
			return "quests is invalid"
		end
	end
	for _, key in { "daily", "weekly" } do
		if type(quests[key]) ~= "table" then
			return "quests is invalid"
		end
		for id, count in quests[key] do
			if type(id) ~= "string" or not isCount(count) then
				return "quests is invalid"
			end
		end
	end
	for _, key in { "dailyClaimed", "weeklyClaimed", "history" } do
		if type(quests[key]) ~= "table" then
			return "quests is invalid"
		end
		for id, flag in quests[key] do
			if type(id) ~= "string" or flag ~= true then
				return "quests is invalid"
			end
		end
	end
	return nil
end

local function validateCodes(codes: any): string?
	if type(codes.redeemed) ~= "table" then
		return "codes is invalid"
	end
	for code, flag in codes.redeemed do
		if type(code) ~= "string" or flag ~= true then
			return "codes is invalid"
		end
	end
	return nil
end

local function validateFeedback(feedback: any): string?
	local last = feedback.last
	if type(last) ~= "number" or last ~= last or last < -1 or last % 1 ~= 0 or last == math.huge then
		return "feedback is invalid"
	end
	return nil
end

local function validatePurchases(purchases: any): string?
	if type(purchases.receipts) ~= "table" then
		return "purchases is invalid"
	end
	for id, at in purchases.receipts do
		if type(id) ~= "string" or not isCount(at) then
			return "purchases is invalid"
		end
	end
	if not isCount(purchases.robuxSpent) then
		return "purchases.robuxSpent is invalid"
	end
	-- The Game Passes with an effect on the numbers, copied by the server
	-- from Roblox (Phase 9): key -> true.
	local passes = purchases.passes
	if passes ~= nil then
		if type(passes) ~= "table" then
			return "purchases is invalid"
		end
		for key, owned in passes do
			if type(key) ~= "string" or owned ~= true then
				return "purchases is invalid"
			end
		end
	end
	local credits = purchases.credits
	if credits ~= nil then
		if type(credits) ~= "table" then
			return "purchases is invalid"
		end
		for key, count in credits do
			if type(key) ~= "string" or not isCount(count) then
				return "purchases is invalid"
			end
		end
	end
	return nil
end

local function validateSettings(settings: any): string?
	if type(settings.announcements) ~= "boolean" then
		return "settings.announcements is invalid"
	end
	for _, name in { "music", "sfx", "lowDetail" } do
		if type(settings[name]) ~= "boolean" then
			return `settings.{name} is invalid`
		end
	end
	return nil
end

local CHECKS: { [string]: (section: any) -> string? } = {
	meta = validateMeta,
	stats = validateStats,
	pets = validatePets,
	settings = validateSettings,
	titles = validateTitles,
	trails = validateTrails,
	potions = validatePotions,
	rewards = validateRewards,
	quests = validateQuests,
	codes = validateCodes,
	purchases = validatePurchases,
	feedback = validateFeedback,
}

-- The sections every profile has, in the order they are checked.
Schema.REQUIRED = table.freeze({ "meta", "stats", "pets", "settings", "titles", "trails", "potions", "rewards", "quests", "codes", "purchases", "feedback" })

local function validateSection(name: string, section: any): string?
	local check = CHECKS[name]
	if check then
		local problem = check(section)
		if problem then
			return problem
		end
	end
	return findUnstorable(section, `data.{name}`, 1)
end

--[[
	Returns nil when data is valid for VERSION, otherwise the reason.

	The data is made of sections under text keys (meta, stats, and later the
	collections). The shape of the top level is always checked (it
	is cheap). `only`, when given, limits the deep checks to those sections:
	PlayerSessions passes the sections an update was allowed to change, the
	others being the very tables that were already checked and frozen.
]]
function Schema.validate(data: unknown, only: { string }?): string?
	if type(data) ~= "table" then
		return "data is not a table"
	end
	local source = data :: { [any]: any }
	for _, name in Schema.REQUIRED do
		if type(source[name]) ~= "table" then
			return `{name} is missing`
		end
	end
	for key in source do
		if type(key) ~= "string" then
			return `data has a key of type {type(key)}`
		end
	end
	if only then
		for _, name in only do
			local section = source[name]
			if section ~= nil then
				local problem = validateSection(name, section)
				if problem then
					return problem
				end
			end
		end
		return nil
	end
	for _, name in Schema.REQUIRED do
		local problem = validateSection(name, source[name])
		if problem then
			return problem
		end
	end
	for name, section in source do
		if not CHECKS[name] then
			local problem = validateSection(name, section)
			if problem then
				return problem
			end
		end
	end
	return nil
end

return table.freeze(Schema)
