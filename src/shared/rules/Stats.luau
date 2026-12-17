--!strict
--[[
	The player's stats, read from and written to the player data. This is the
	only module that knows where Power, the Rebirth count, the Trophies and the
	Stage progress live in the data and how they are stored, and the only one
	that computes what a click is worth.

	Shared on purpose: the server applies a click with it and the client uses
	the very same rule to show the gain right away (client prediction).

	  Stats.powerOf(data)            the Power, as a BigNum
	  Stats.setPower(data, power)    stores a Power into (a draft of) the data
	                                 (and raises the best Power if beaten)
	  Stats.bestPowerOf(data)        the highest Power ever reached (Phase 10)
	  Stats.robuxSpentOf(data) / Stats.addRobuxSpent(data, robux)   the Robux
	                                 spent in the game (Phase 10)
	  Stats.rebirthsOf(data)         Rebirths done so far
	  Stats.setRebirths(data, count) stores the Rebirth count
	  Stats.clickMultiplier(data, pad?)  everything a click is multiplied by:
	                                 Rebirth x the Training Pad the player is
	                                 on (a locked pad counts as none) x the
	                                 Global Multiplier Upgrade x the pets x
	                                 the title x the trail x a Power potion
	                                 x the friends here (Phase 10)
	  Stats.friendsFactorOf(friends) 1 + perFriend x the player's friends in
	                                 the same server (spec 19; not saved: the
	                                 server counts them, the client gets the
	                                 count in the attribute FriendsHere)
	  Every function below that takes `pad?` also takes `friends?` after it
	  (nil: none).
	  Stats.clickGain(data, pad?)    Power earned by one click:
	                                 base x clickMultiplier; the base is the
	                                 equipped Brainrot's (none: click.power)
	  Stats.addClicks(data, count, pad?)  adds that many clicks to the Power:
	                                 the one way clicks of any source count.
	                                 The Power stays WHOLE (decided
	                                 2026-12-13): the fraction of a gain is
	                                 kept (stats.powerCarry) and joins the
	                                 next one, so x1.2 gives 1, 1, 1, 1, 2
	  Stats.clicksGain(data, count, pad?, carry?) -> (whole, carry)
	                                 what addClicks would add, and the
	                                 fraction left (client prediction)
	  Stats.powerCarryOf(data)       the fraction kept, in [0, 1)
	  Stats.trophiesOf(data)         Trophies owned, as a BigNum
	  Stats.setTrophies(data, amount)
	  Stats.addTrophies(data, amount)  adds a BigNum of Trophies
	  Stats.highestStageClearedOf(data)  the highest Stage ever cleared (0: none)
	  Stats.setHighestStageCleared(data, stage)
	  Stats.upgradeLevelOf(data, id)   the level bought (0: none)
	  Stats.setUpgradeLevel(data, id, level)
	  Stats.upgradeValue(data, id)     that Upgrade's value now (Upgrades rules)
	  Stats.ownsBrainrot(data, id)     bought it (Phase 6)
	  Stats.addBrainrot(data, id)      marks it bought
	  Stats.equippedBrainrotOf(data)   the id equipped, or nil
	  Stats.equipBrainrot(data, id?)   equips one owned (nil: none)
	  Stats.clickBaseOf(data)          the click's base: the equipped
	                                   Brainrot's, or click.power

	Pets (Phase 7; the `pets` section):
	  Stats.petsOf(data) -> { [uid]: { s, t } }   owned pets
	  Stats.petCount(data) / Stats.equippedPetsOf(data) -> { uid }
	  Stats.petSlotsOf(data)           how many can be equipped
	  Stats.petMultiplierOf(data, uid) / Stats.petsMultiplierOf(data)
	  Stats.addPet(data, species, tier) -> uid   (marks the species seen)
	  Stats.hasSeenPet(data, species)  had it at least once
	  Stats.removePet(data, uid)       also unequips it
	  Stats.equipPet(data, uid) / Stats.unequipPet(data, uid)
	  Stats.petLuckOf(data)            Luck for eggs (1 without the Upgrade)
	  Stats.announcementsOn(data)      sees other players' big rolls
	  Stats.SETTINGS                   the player's switches and their
	                                   defaults (Phase 8): announcements,
	                                   music, sfx, lowDetail
	  Stats.settingOf(data, name) -> boolean

	Titles (Phase 7; the `titles` section):
	  Stats.titlesOf(data) -> { [id]: true }   owned titles
	  Stats.ownsTitle(data, id) / Stats.addTitle(data, id)
	  Stats.equippedTitleOf(data) -> id?
	  Stats.equipTitle(data, id?)      equips one owned (nil: none)
	  Stats.titleMultiplierOf(data)    the equipped title's (1 with none)
	  Stats.titleLuckOf(data)          Luck for rolls: the Title Luck Upgrade
	                                   x the trail's (1 with neither)

	Potions (Phase 8; the `potions` section: { [kind] = seconds left }):
	  Stats.potionSecondsOf(data, kind)  time left (0: not active)
	  Stats.potionFactorOf(data, kind)   its factor while active, else 1
	  Stats.ownsPass(data, key)          a Game Pass with an effect (Phase 9),
	                                     as the server copied it
	  Stats.passFactorOf(data, effect)   "power" / "trophies": the owned
	                                     passes' factors together, else 1
	  Stats.setPasses(data, list)        (server) the passes owned now;
	                                     returns whether anything changed
	  Stats.addPotion(data, kind, seconds)  adds time (never stacks the effect)
	  Stats.trophyBonusOf(data)        what rewards' Trophies are multiplied
	                                   by: Trophy Bonus x a Trophy potion

	Rewards (Phase 8; the `rewards` section, rules in shared/rules/Rewards):
	  Stats.rewardTimerOf(data, id)    seconds that playtime timer has run
	  Stats.giveReward(data, reward) -> Trophies   adds a reward's Trophies
	                                   (from the best Stage cleared) and its
	                                   potions; the update needs
	                                   Stats.REWARD_GIVE_SECTIONS

	Purchase credits (Phase 9; the `purchases` section): a product bought
	and not used yet, by key of Shared.config.Products.
	  Stats.creditsOf(data, key) -> number
	  Stats.addCredit(data, key)
	  Stats.useCredit(data, key) -> boolean   takes one if there is one

	Trails (Phase 7; the `trails` section):
	  Stats.trailsOf(data) -> { [id]: true }   owned trails
	  Stats.ownsTrail(data, id) / Stats.addTrail(data, id)
	  Stats.equippedTrailOf(data) -> id?
	  Stats.equipTrail(data, id?)      equips one owned (nil: none)
	  Stats.trailMultiplierOf(data) / Stats.trailTitleLuckOf(data)
	                                   the equipped trail's (1 with none)

	What the Upgrades change (Phase 5), the one place both sides read:
	  Stats.damageFactorOf(data)       strike damage x this (Damage)
	  Stats.healthFactorOf(data)       max health x this (Max Health)
	  Stats.lightCooldownOf(data)      the light strike's wait (Attack Speed)
	  Stats.walkSpeedOf(data)          studs per second (Movement Speed)
	  Stats.trophyRewardOf(data, amount)  Trophies a reward really pays:
	                                   amount x Trophy Bonus, whole below 1e15
	  Stats.withTrophyBonus(amount, bonus)  the same from the bonus alone
	                                   (screens that only know the bonus)

	The pad is not part of the data (it is where the player is standing), so it
	is passed in. Multipliers of later phases (pets...) join clickMultiplier.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rebirth = require(script.Parent.Rebirth)
local Pads = require(script.Parent.Pads)
local Upgrades = require(script.Parent.Upgrades)
local Brainrots = require(script.Parent.Brainrots)
local Pets = require(script.Parent.Pets)
local Titles = require(script.Parent.Titles)
local Trails = require(script.Parent.Trails)
local Potions = require(script.Parent.Potions)
local Rewards = require(script.Parent.Rewards)

type BigNum = BigNum.BigNum

local Stats = {}

-- The data sections Stats reads and writes. An update whose mutator only
-- uses Stats passes this, so only `stats` is copied, checked and resent.
Stats.SECTIONS = table.freeze({ "stats" })
-- For changes to the pets alone, and to the pets with the Trophies.
Stats.PET_SECTIONS = table.freeze({ "pets" })
Stats.PET_AND_STATS_SECTIONS = table.freeze({ "pets", "stats" })
-- For changes to the titles alone, and to the titles with the Trophies.
Stats.TITLE_SECTIONS = table.freeze({ "titles" })
Stats.TITLE_AND_STATS_SECTIONS = table.freeze({ "titles", "stats" })
-- For changes to the trails alone, and to the trails with the Trophies.
Stats.TRAIL_SECTIONS = table.freeze({ "trails" })
Stats.TRAIL_AND_STATS_SECTIONS = table.freeze({ "trails", "stats" })
-- For changes to the potions alone.
Stats.POTION_SECTIONS = table.freeze({ "potions" })
-- For the rewards' own state, and for giving a reward (Trophies, potions).
Stats.REWARD_SECTIONS = table.freeze({ "rewards" })
Stats.REWARD_GIVE_SECTIONS = table.freeze({ "rewards", "stats", "potions" })
-- For the quests' own progress, and for giving a quest's reward.
Stats.QUEST_SECTIONS = table.freeze({ "quests" })
Stats.QUEST_GIVE_SECTIONS = table.freeze({ "quests", "stats", "potions" })
-- For the player's choices, and for giving a code's reward.
Stats.SETTINGS_SECTIONS = table.freeze({ "settings" })
Stats.CODE_GIVE_SECTIONS = table.freeze({ "codes", "stats", "potions" })
-- For the purchase credits.
Stats.PURCHASE_SECTIONS = table.freeze({ "purchases" })
-- A message at the FEEDBACK totem and its reward (Phase 10).
Stats.FEEDBACK_GIVE_SECTIONS = table.freeze({ "feedback", "stats", "potions" })

-- The UTC day of the last message sent at the FEEDBACK totem (-1: never).
function Stats.feedbackLastOf(data: any): number
	local feedback = data.feedback
	local last = if type(feedback) == "table" then feedback.last else nil
	return if type(last) == "number" then last else -1
end

function Stats.setFeedbackLast(data: any, day: number)
	data.feedback.last = day
end

local CLICK_POWER = Balance.click.power
assert(
	type(CLICK_POWER) == "number" and CLICK_POWER > 0 and CLICK_POWER < math.huge,
	"Balance.click.power must be a finite number > 0"
)
local BASE_CLICK_GAIN = BigNum.fromNumber(CLICK_POWER)

function Stats.powerOf(data: any): BigNum
	local power = BigNum.deserialize(data.stats.power)
	-- Stored data is validated on every load and save, so this means a bug.
	assert(power, "Stats.powerOf: stats.power is not a valid BigNum")
	return power
end

function Stats.setPower(data: any, power: BigNum)
	data.stats.power = BigNum.serialize(power)
	-- The best Power only grows; data without one (older shapes in tests)
	-- is left alone.
	local best = BigNum.deserialize(data.stats.bestPower)
	if best and BigNum.gt(power, best) then
		data.stats.bestPower = data.stats.power
	end
end

-- The highest Power ever reached (the Power ranking); never below the Power.
function Stats.bestPowerOf(data: any): BigNum
	local best = BigNum.deserialize(data.stats.bestPower)
	local power = Stats.powerOf(data)
	return if best and BigNum.gte(best, power) then best else power
end

function Stats.robuxSpentOf(data: any): number
	local purchases = data.purchases
	local spent = if type(purchases) == "table" then purchases.robuxSpent else nil
	return if type(spent) == "number" and spent >= 0 then spent else 0
end

-- Adds Robux spent (a whole number > 0; anything else is ignored).
function Stats.addRobuxSpent(data: any, robux: number)
	if type(robux) ~= "number" or robux <= 0 or robux % 1 ~= 0 or robux == math.huge then
		return
	end
	data.purchases.robuxSpent = Stats.robuxSpentOf(data) + robux
end

function Stats.rebirthsOf(data: any): number
	local rebirths = data.stats.rebirths
	-- Stored data is validated on every load and save, so this means a bug.
	assert(type(rebirths) == "number" and rebirths >= 0 and rebirths % 1 == 0, "Stats.rebirthsOf: stats.rebirths is invalid")
	return rebirths
end

function Stats.setRebirths(data: any, rebirths: number)
	data.stats.rebirths = rebirths
end

local PASS_EFFECTS: { [string]: { [string]: number } } = Balance.passes.effects :: any

function Stats.ownsPass(data: any, key: string): boolean
	local purchases = data.purchases
	local passes = if type(purchases) == "table" then purchases.passes else nil
	return type(passes) == "table" and passes[key] == true
end

function Stats.passFactorOf(data: any, effect: string): number
	local factor = 1
	for key, effects in PASS_EFFECTS do
		local value = effects[effect]
		if value and Stats.ownsPass(data, key) then
			factor *= value
		end
	end
	return factor
end

-- The pet slots the passes add.
local function passSlots(data: any): number
	local slots = 0
	for key, effects in PASS_EFFECTS do
		local value = effects.petSlots
		if value and Stats.ownsPass(data, key) then
			slots += value
		end
	end
	return slots
end

-- Only passes with an effect are kept; returns whether anything changed.
function Stats.setPasses(data: any, owned: { string }): boolean
	local wanted: { [string]: boolean } = {}
	for _, key in owned do
		if PASS_EFFECTS[key] then
			wanted[key] = true
		end
	end
	local current = data.purchases.passes or {}
	local same = true
	for key in wanted do
		if current[key] ~= true then
			same = false
		end
	end
	for key in current do
		if wanted[key] ~= true then
			same = false
		end
	end
	if same then
		return false
	end
	data.purchases.passes = if next(wanted) == nil then nil else wanted
	return true
end

local PER_FRIEND = Balance.friends.perFriend
assert(type(PER_FRIEND) == "number" and PER_FRIEND >= 0 and PER_FRIEND < math.huge, "Balance.friends.perFriend must be a number >= 0")

function Stats.friendsFactorOf(friends: number?): number
	local count = if type(friends) == "number" and friends == friends then math.clamp(math.floor(friends), 0, 1000) else 0
	return 1 + PER_FRIEND * count
end

function Stats.clickMultiplier(data: any, pad: number?, friends: number?): BigNum
	local rebirths = Stats.rebirthsOf(data)
	local multiplier = BigNum.mul(Rebirth.default.multiplierOf(rebirths), Pads.default.multiplierFor(pad, rebirths))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.upgradeValue(data, "globalMultiplier")))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.petsMultiplierOf(data)))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.titleMultiplierOf(data)))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.trailMultiplierOf(data)))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.passFactorOf(data, "power")))
	multiplier = BigNum.mul(multiplier, BigNum.fromNumber(Stats.friendsFactorOf(friends)))
	return BigNum.mul(multiplier, BigNum.fromNumber(Stats.potionFactorOf(data, "power")))
end

function Stats.ownsBrainrot(data: any, id: string): boolean
	local brainrots = data.stats.brainrots
	return type(brainrots) == "table" and type(brainrots.owned) == "table" and brainrots.owned[id] == true
end

function Stats.addBrainrot(data: any, id: string)
	data.stats.brainrots.owned[id] = true
end

function Stats.equippedBrainrotOf(data: any): string?
	local brainrots = data.stats.brainrots
	local equipped = if type(brainrots) == "table" then brainrots.equipped else nil
	return if type(equipped) == "string" then equipped else nil
end

-- Equips one the player owns (nil: none). Equipping one not owned is a bug.
function Stats.equipBrainrot(data: any, id: string?)
	assert(id == nil or Stats.ownsBrainrot(data, id), "Stats.equipBrainrot: not owned")
	data.stats.brainrots.equipped = id
end

-- The click's base: the equipped Brainrot's, or click.power with none (or
-- with one no longer in Balance).
function Stats.clickBaseOf(data: any): BigNum
	local equipped = Stats.equippedBrainrotOf(data)
	if equipped and Brainrots.default.has(equipped) then
		return BigNum.fromNumber(Brainrots.default.baseOf(equipped))
	end
	return BASE_CLICK_GAIN
end

-- Pets ------------------------------------------------------------------------

local function petsSection(data: any): any
	local pets = data.pets
	return if type(pets) == "table" then pets else nil
end

-- p: true for a pet from a paid egg (Phase 9): it sells for 0 Trophies.
function Stats.petsOf(data: any): { [string]: { s: string, t: number, p: boolean? } }
	local pets = petsSection(data)
	return if pets then pets.owned else {}
end

function Stats.petCount(data: any): number
	local count = 0
	for _ in Stats.petsOf(data) do
		count += 1
	end
	return count
end

function Stats.equippedPetsOf(data: any): { string }
	local pets = petsSection(data)
	return if pets then pets.equipped else {}
end

-- How many pets can be equipped: the Pet Slots Upgrade ("Equipped Pet
-- Slots"), 1 without it. Whole, whatever the rounding of the steps.
function Stats.petSlotsOf(data: any): number
	if not Upgrades.default.has("petSlots") then
		return 1 + passSlots(data)
	end
	return math.floor(Stats.upgradeValue(data, "petSlots") + 1e-6) + passSlots(data)
end

function Stats.petLuckOf(data: any): number
	local upgrade = if Upgrades.default.has("petLuck") then Stats.upgradeValue(data, "petLuck") else 1
	return upgrade * Stats.potionFactorOf(data, "luck")
end

-- A pet's multiplier; 0 for one no longer in Balance (it gives nothing).
function Stats.petMultiplierOf(data: any, uid: string): number
	local pet = Stats.petsOf(data)[uid]
	if pet == nil or not Pets.default.hasSpecies(pet.s) or pet.t >= Pets.default.tierCount() then
		return 0
	end
	return Pets.default.multiplierOf(pet.s, pet.t)
end

-- The equipped pets together (1 with none), counting only up to the slots.
function Stats.petsMultiplierOf(data: any): number
	local multipliers = {}
	local slots = Stats.petSlotsOf(data)
	for index, uid in Stats.equippedPetsOf(data) do
		if index > slots then
			break
		end
		local multiplier = Stats.petMultiplierOf(data, uid)
		if multiplier > 0 then
			table.insert(multipliers, multiplier)
		end
	end
	return Pets.default.total(multipliers)
end

function Stats.addPet(data: any, species: string, tier: number, paid: boolean?): string
	local pets = data.pets
	local uid = tostring(pets.next)
	pets.next += 1
	pets.owned[uid] = { s = species, t = tier, p = if paid then true else nil }
	if type(pets.seen) == "table" then
		pets.seen[species] = true
	end
	return uid
end

function Stats.hasSeenPet(data: any, species: string): boolean
	local pets = petsSection(data)
	return pets ~= nil and type(pets.seen) == "table" and pets.seen[species] == true
end

function Stats.removePet(data: any, uid: string)
	Stats.unequipPet(data, uid)
	data.pets.owned[uid] = nil
end

function Stats.equipPet(data: any, uid: string)
	assert(data.pets.owned[uid], "Stats.equipPet: not owned")
	if not table.find(data.pets.equipped, uid) then
		table.insert(data.pets.equipped, uid)
	end
end

function Stats.unequipPet(data: any, uid: string)
	local at = table.find(data.pets.equipped, uid)
	if at then
		table.remove(data.pets.equipped, at)
	end
end

-- Titles ----------------------------------------------------------------------

local function titlesSection(data: any): any
	local titles = data.titles
	return if type(titles) == "table" then titles else nil
end

function Stats.titlesOf(data: any): { [string]: boolean }
	local titles = titlesSection(data)
	return if titles then titles.owned else {}
end

function Stats.ownsTitle(data: any, id: string): boolean
	return Stats.titlesOf(data)[id] == true
end

function Stats.addTitle(data: any, id: string)
	data.titles.owned[id] = true
end

function Stats.equippedTitleOf(data: any): string?
	local titles = titlesSection(data)
	local equipped = if titles then titles.equipped else nil
	return if type(equipped) == "string" then equipped else nil
end

-- Equips one the player owns (nil: none). Equipping one not owned is a bug.
function Stats.equipTitle(data: any, id: string?)
	assert(id == nil or Stats.ownsTitle(data, id), "Stats.equipTitle: not owned")
	data.titles.equipped = id
end

-- The equipped title's multiplier: 1 with none or with one no longer in
-- Balance (it gives nothing).
function Stats.titleMultiplierOf(data: any): number
	local equipped = Stats.equippedTitleOf(data)
	if equipped and Titles.default.has(equipped) then
		return Titles.default.multiplierOf(equipped)
	end
	return 1
end

function Stats.titleLuckOf(data: any): number
	local upgrade = if Upgrades.default.has("titleLuck") then Stats.upgradeValue(data, "titleLuck") else 1
	return upgrade * Stats.trailTitleLuckOf(data) * Stats.potionFactorOf(data, "luck")
end

-- Potions ----------------------------------------------------------------------

function Stats.potionSecondsOf(data: any, kind: string): number
	local potions = data.potions
	local seconds = if type(potions) == "table" then potions[kind] else nil
	return if type(seconds) == "number" and seconds > 0 then seconds else 0
end

-- A potion that is not (or no longer) in Balance does nothing.
function Stats.potionFactorOf(data: any, kind: string): number
	if Stats.potionSecondsOf(data, kind) <= 0 or not Potions.default.has(kind) then
		return 1
	end
	return Potions.default.factorOf(kind)
end

function Stats.addPotion(data: any, kind: string, seconds: number)
	assert(Potions.default.has(kind), "Stats.addPotion: unknown potion")
	assert(type(seconds) == "number" and seconds > 0 and seconds < math.huge, "Stats.addPotion: seconds must be > 0")
	data.potions[kind] = Stats.potionSecondsOf(data, kind) + seconds
end

-- Purchase credits ---------------------------------------------------------------

function Stats.creditsOf(data: any, key: string): number
	local purchases = data.purchases
	local credits = if type(purchases) == "table" then purchases.credits else nil
	local count = if type(credits) == "table" then credits[key] else nil
	return if type(count) == "number" and count > 0 then count else 0
end

function Stats.addCredit(data: any, key: string)
	data.purchases.credits = data.purchases.credits or {}
	data.purchases.credits[key] = Stats.creditsOf(data, key) + 1
end

function Stats.useCredit(data: any, key: string): boolean
	local count = Stats.creditsOf(data, key)
	if count <= 0 then
		return false
	end
	data.purchases.credits[key] = if count > 1 then count - 1 else nil
	return true
end

-- Rewards ----------------------------------------------------------------------

function Stats.rewardTimerOf(data: any, id: string): number
	local rewards = data.rewards
	local timers = if type(rewards) == "table" then rewards.timers else nil
	local seconds = if type(timers) == "table" then timers[id] else nil
	return if type(seconds) == "number" and seconds > 0 then seconds else 0
end

function Stats.giveReward(data: any, reward: Rewards.Reward): BigNum
	local trophies = Rewards.default.trophiesOf(reward, Stats.highestStageClearedOf(data))
	if not BigNum.isZero(trophies) then
		Stats.addTrophies(data, trophies)
	end
	for _, potion in reward.potions or {} do
		Stats.addPotion(data, potion.kind, potion.seconds)
	end
	return trophies
end

function Stats.trophyBonusOf(data: any): number
	return Stats.upgradeValue(data, "trophyBonus") * Stats.potionFactorOf(data, "trophy") * Stats.passFactorOf(data, "trophies")
end

-- Trails ----------------------------------------------------------------------

local function trailsSection(data: any): any
	local trails = data.trails
	return if type(trails) == "table" then trails else nil
end

function Stats.trailsOf(data: any): { [string]: boolean }
	local trails = trailsSection(data)
	return if trails then trails.owned else {}
end

function Stats.ownsTrail(data: any, id: string): boolean
	return Stats.trailsOf(data)[id] == true
end

function Stats.addTrail(data: any, id: string)
	data.trails.owned[id] = true
end

function Stats.equippedTrailOf(data: any): string?
	local trails = trailsSection(data)
	local equipped = if trails then trails.equipped else nil
	return if type(equipped) == "string" then equipped else nil
end

-- Equips one the player owns (nil: none). Equipping one not owned is a bug.
function Stats.equipTrail(data: any, id: string?)
	assert(id == nil or Stats.ownsTrail(data, id), "Stats.equipTrail: not owned")
	data.trails.equipped = id
end

-- The equipped trail that still exists in Balance (nil: none counts).
local function wornTrail(data: any): string?
	local equipped = Stats.equippedTrailOf(data)
	return if equipped and Trails.default.has(equipped) then equipped else nil
end

function Stats.trailMultiplierOf(data: any): number
	local worn = wornTrail(data)
	return if worn then Trails.default.multiplierOf(worn) else 1
end

function Stats.trailTitleLuckOf(data: any): number
	local worn = wornTrail(data)
	return if worn then Trails.default.titleLuckOf(worn) else 1
end

-- The switches of the Settings panel, in its order, with their defaults
-- (decided 2026-12-15).
Stats.SETTINGS = table.freeze({
	table.freeze({ name = "music", default = true }),
	table.freeze({ name = "sfx", default = true }),
	table.freeze({ name = "lowDetail", default = false }),
	table.freeze({ name = "announcements", default = true }),
})

function Stats.settingOf(data: any, name: string): boolean
	local settings = data.settings
	local value = if type(settings) == "table" then settings[name] else nil
	if type(value) == "boolean" then
		return value
	end
	for _, entry in Stats.SETTINGS do
		if entry.name == name then
			return entry.default
		end
	end
	return false
end

function Stats.announcementsOn(data: any): boolean
	return Stats.settingOf(data, "announcements")
end

function Stats.clickGain(data: any, pad: number?, friends: number?): BigNum
	return BigNum.mul(Stats.clickBaseOf(data), Stats.clickMultiplier(data, pad, friends))
end

-- Beyond this the Power has no fractions to keep (BigNum keeps 15 digits).
local CARRY_LIMIT = 15

function Stats.powerCarryOf(data: any): number
	local carry = data.stats.powerCarry
	return if type(carry) == "number" then carry else 0
end

-- The whole Power `count` clicks give now, starting from `carry` (the
-- data's by default), and the fraction left for the next gain.
function Stats.clicksGain(data: any, count: number, pad: number?, carry: number?, friends: number?): (BigNum, number)
	local gain = BigNum.mul(Stats.clickGain(data, pad, friends), BigNum.fromNumber(count))
	local kept = carry or Stats.powerCarryOf(data)
	if gain.e >= CARRY_LIMIT then
		return gain, kept
	end
	local total = BigNum.toNumber(gain) + kept
	-- The tiny allowance absorbs rounding such as 0.2 x 5 = 0.99999...
	local whole = math.floor(total + 1e-9)
	return BigNum.fromNumber(whole), math.clamp(total - whole, 0, 0.999999)
end

-- Adds `count` clicks (by hand, automatic or passive) to (a draft of) the
-- data: the Power gains a whole number and keeps the fraction for later.
function Stats.addClicks(data: any, count: number, pad: number?, friends: number?)
	local whole, carry = Stats.clicksGain(data, count, pad, nil, friends)
	Stats.setPower(data, BigNum.add(Stats.powerOf(data), whole))
	data.stats.powerCarry = carry
end

function Stats.trophiesOf(data: any): BigNum
	local trophies = BigNum.deserialize(data.stats.trophies)
	-- Stored data is validated on every load and save, so this means a bug.
	assert(trophies, "Stats.trophiesOf: stats.trophies is not a valid BigNum")
	return trophies
end

function Stats.setTrophies(data: any, trophies: BigNum)
	data.stats.trophies = BigNum.serialize(trophies)
end

function Stats.addTrophies(data: any, amount: BigNum)
	Stats.setTrophies(data, BigNum.add(Stats.trophiesOf(data), amount))
end

function Stats.highestStageClearedOf(data: any): number
	local stage = data.stats.highestStageCleared
	-- Stored data is validated on every load and save, so this means a bug.
	assert(
		type(stage) == "number" and stage >= 0 and stage % 1 == 0,
		"Stats.highestStageClearedOf: stats.highestStageCleared is invalid"
	)
	return stage
end

function Stats.setHighestStageCleared(data: any, stage: number)
	data.stats.highestStageCleared = stage
end

function Stats.upgradeLevelOf(data: any, id: string): number
	local upgrades = data.stats.upgrades
	local level = if type(upgrades) == "table" then upgrades[id] else nil
	-- A level above the Upgrade's current maximum (Balance lowered it) counts
	-- as the maximum.
	local rules = Upgrades.default
	if type(level) ~= "number" then
		return 0
	end
	return if rules.has(id) then math.min(level, rules.maxLevel(id)) else level
end

function Stats.setUpgradeLevel(data: any, id: string, level: number)
	data.stats.upgrades[id] = level
end

function Stats.upgradeValue(data: any, id: string): number
	return Upgrades.default.valueAt(id, Stats.upgradeLevelOf(data, id))
end

function Stats.damageFactorOf(data: any): number
	return Stats.upgradeValue(data, "damage")
end

function Stats.healthFactorOf(data: any): number
	return Stats.upgradeValue(data, "maxHealth")
end

function Stats.lightCooldownOf(data: any): number
	return Stats.upgradeValue(data, "attackSpeed")
end

function Stats.walkSpeedOf(data: any): number
	return Stats.upgradeValue(data, "moveSpeed")
end

-- Below this, a reward is rounded to whole Trophies.
local WHOLE_TROPHIES = 1e15

function Stats.withTrophyBonus(amount: BigNum, bonus: number): BigNum
	local value = BigNum.mul(amount, BigNum.fromNumber(bonus))
	local plain = BigNum.toNumber(value)
	if plain < WHOLE_TROPHIES then
		return BigNum.fromNumber(math.floor(plain + 0.5 + 1e-9 * plain))
	end
	return value
end

function Stats.trophyRewardOf(data: any, amount: BigNum): BigNum
	return Stats.withTrophyBonus(amount, Stats.trophyBonusOf(data))
end

return table.freeze(Stats)
