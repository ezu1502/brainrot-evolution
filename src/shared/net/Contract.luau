--!strict
-- Every remote of the game. Anything not listed here does not exist.
local Balance = require(script.Parent.Parent.config.Balance)

export type Inbound = {
	-- Per player: bursts of `burst`, refilling `perSecond`.
	burst: number,
	perSecond: number,
	-- Receives the arguments exactly as the client sent them.
	validate: (...unknown) -> boolean,
}

local function noArguments(...: unknown): boolean
	return select("#", ...) == 0
end

-- The auto-clicker modes a player may ask for.
local AUTO_CLICK_MODES: { [string]: boolean } = { off = true, free = true, op = true }
table.freeze(AUTO_CLICK_MODES)

local function oneAutoClickMode(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local mode = ...
	return type(mode) == "string" and AUTO_CLICK_MODES[mode] == true
end

-- One destination id, e.g. "World1:stage:3" (Shared.rules.Destinations
-- reads it; anything it cannot read is refused there).
local function oneDestination(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local id = ...
	return type(id) == "string" and #id >= 1 and #id <= 64
end

-- One Upgrade id (Shared.rules.Upgrades decides if it exists).
local function oneUpgradeId(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local id = ...
	return type(id) == "string" and #id >= 1 and #id <= 32
end

local function oneStrikeKind(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local kind = ...
	return kind == "light" or kind == "heavy"
end

-- The choices of the "You Died!" screen.
local DEATH_CHOICES: { [string]: boolean } = { ["return"] = true, revive = true, clear = true }
table.freeze(DEATH_CHOICES)

local function oneDeathChoice(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local choice = ...
	return type(choice) == "string" and DEATH_CHOICES[choice] == true
end

-- Exactly one positive whole number, such as an id.
local function oneId(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local id = ...
	return type(id) == "number" and id >= 1 and id % 1 == 0 and id < 2 ^ 53
end

-- One pet uid: a short text of digits (the server checks it is the player's).
local function onePetUid(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local uid = ...
	return type(uid) == "string" and #uid >= 1 and #uid <= 12 and string.match(uid, "^%d+$") ~= nil
end

-- A pet species id and a tier (0, 1...): what to fuse.
local function oneFusion(...: unknown): boolean
	if select("#", ...) ~= 2 then
		return false
	end
	local species, tier = ...
	return type(species) == "string"
		and #species >= 1
		and #species <= 32
		and type(tier) == "number"
		and tier >= 0
		and tier <= 10
		and tier % 1 == 0
end

-- One short id of a title or a trail (Shared.rules.Titles / Trails decide
-- if it exists; the server checks it is the player's or for sale).
local function oneShortId(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local id = ...
	return type(id) == "string" and #id >= 1 and #id <= 32
end

local function eggAndCount(...: unknown): boolean
	if select("#", ...) ~= 2 then
		return false
	end
	local index, count = ...
	return type(index) == "number" and index >= 1 and index <= 50 and index % 1 == 0
		and type(count) == "number" and count >= 1 and count <= 100 and count % 1 == 0
end

local function oneSwitch(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local on = ...
	return type(on) == "boolean"
end

local toServer: { [string]: Inbound } = {
	-- The client is listening and wants the current state.
	RequestSync = { burst = 3, perSecond = 0.5, validate = noArguments },
	-- The player asks to try loading their data again.
	RetryLoad = { burst = 2, perSecond = 0.2, validate = noArguments },
	-- The player clicked. No arguments: the server decides what a click is
	-- worth. The limit is a balancing value, so it lives in Balance.
	Click = {
		burst = Balance.click.rate.burst,
		perSecond = Balance.click.rate.perSecond,
		validate = noArguments,
	},
	-- The player asks for a Rebirth. No arguments: the server checks the
	-- Level and applies it. Pressed by hand, so a low limit.
	Rebirth = { burst = 2, perSecond = 1, validate = noArguments },
	-- The player turns an auto-clicker on or off: exactly one of "off",
	-- "free" or "op". The server checks that "op" is allowed and answers
	-- with AutoClickState.
	SetAutoClick = { burst = 4, perSecond = 2, validate = oneAutoClickMode },
	-- The player popped a bubble: its id. The server checks it is theirs and
	-- still there. At most a few bubbles are on screen at once.
	CollectBubble = { burst = 6, perSecond = 4, validate = oneId },
	-- The player strikes inside a Stage: "light" or "heavy". The client sends
	-- one only when its own timer allows; the server checks the same timer.
	-- The limit only stops floods: the timer is the real rule.
	Strike = { burst = 6, perSecond = 6, validate = oneStrikeKind },
	-- The player's choice on the "You Died!" screen: "return", "revive" or
	-- "clear". The server checks they are dead and may have it.
	DeathChoice = { burst = 3, perSecond = 1, validate = oneDeathChoice },
	-- The player picked a TELEPORT destination: its id. The server checks
	-- it exists, is open to them and they are not on a run.
	Teleport = { burst = 2, perSecond = 1, validate = oneDestination },
	-- The player buys one level of an Upgrade: its id. The server checks it
	-- exists, is below its last level and the Trophies are enough.
	BuyUpgrade = { burst = 6, perSecond = 4, validate = oneUpgradeId },
	-- Pets (Phase 7): the server checks each pet is the player's.
	PetEquip = { burst = 8, perSecond = 6, validate = onePetUid },
	PetUnequip = { burst = 8, perSecond = 6, validate = onePetUid },
	PetEquipBest = { burst = 2, perSecond = 1, validate = noArguments },
	PetSell = { burst = 8, perSecond = 6, validate = onePetUid },
	PetFuse = { burst = 3, perSecond = 2, validate = oneFusion },
	-- An egg stand's index and how many to open (the server checks both).
	OpenEgg = { burst = 4, perSecond = 2, validate = eggAndCount },
	-- A paid egg from the SHOP (Phase 9): the same, from anywhere; the server
	-- opens Roblox's purchase.
	BuyPaidEgg = { burst = 3, perSecond = 1, validate = eggAndCount },
	-- A message at the FEEDBACK totem (Phase 10): its text. A slow limit (one
	-- a day counts); the server checks the size again.
	SendFeedback = { burst = 2, perSecond = 0.1, validate = function(...: unknown): boolean
		if select("#", ...) ~= 1 then
			return false
		end
		local text = ...
		return type(text) == "string" and #text >= 1 and #text <= 4000
	end },
	-- A potion of the SHOP, with Trophies (Phase 9): its kind.
	BuyPotion = { burst = 4, perSecond = 2, validate = oneShortId },
	-- Auto Hatch at an egg stand's index; 0 turns it off.
	SetAutoHatch = { burst = 4, perSecond = 2, validate = function(...: unknown): boolean
		if select("#", ...) ~= 1 then
			return false
		end
		local index = ...
		return type(index) == "number" and index >= 0 and index <= 50 and index % 1 == 0
	end },
	-- Auto Rebirth on (true) or off (false) (Game Pass, Phase 9); the server
	-- answers AutoRebirthState.
	SetAutoRebirth = { burst = 4, perSecond = 2, validate = oneSwitch },
	-- Titles (Phase 7). One roll per press: the server takes the price.
	RollTitle = { burst = 4, perSecond = 3, validate = noArguments },
	-- Auto Roll on (true) or off (false); the server answers AutoRollState.
	SetAutoRoll = { burst = 4, perSecond = 2, validate = oneSwitch },
	TitleEquip = { burst = 6, perSecond = 4, validate = oneShortId },
	TitleUnequip = { burst = 4, perSecond = 2, validate = noArguments },
	-- Trails (Phase 7): buy one (the server checks it is sold, not owned and
	-- paid), wear one owned, or none.
	BuyTrail = { burst = 3, perSecond = 2, validate = oneShortId },
	TrailEquip = { burst = 6, perSecond = 4, validate = oneShortId },
	TrailUnequip = { burst = 4, perSecond = 2, validate = noArguments },
	-- Rewards (Phase 8): claim today's login day, or a ready playtime timer
	-- (its id). The server checks it is due.
	ClaimLogin = { burst = 2, perSecond = 1, validate = noArguments },
	ClaimPlaytime = { burst = 4, perSecond = 2, validate = oneShortId },
	-- Claim a finished quest: its id (the server checks it is open, done and
	-- not claimed yet).
	ClaimQuest = { burst = 6, perSecond = 3, validate = oneShortId },
	-- Use a purchase credit kept for later (Phase 9): its product key
	-- ("skipStage", "restoreStreak"); the server checks it has one and may.
	UseCredit = { burst = 3, perSecond = 1, validate = oneShortId },
	-- Settings (Phase 8): one switch (its name) on or off (true / false); the
	-- server checks the name.
	SetSetting = { burst = 6, perSecond = 3, validate = function(...: unknown): boolean
		if select("#", ...) ~= 2 then
			return false
		end
		local name, on = ...
		return type(name) == "string" and #name >= 1 and #name <= 32 and type(on) == "boolean"
	end },
	-- A code typed by the player. A slow limit, so codes cannot be guessed
	-- by trying many.
	RedeemCode = { burst = 3, perSecond = 0.2, validate = function(...: unknown): boolean
		if select("#", ...) ~= 1 then
			return false
		end
		local text = ...
		return type(text) == "string" and #text >= 1 and #text <= 32
	end },
}

for name, definition in toServer do
	-- A broken limit would block or flood a remote: refuse to start instead.
	assert(
		type(definition.burst) == "number" and definition.burst >= 1,
		`Contract: {name}.burst must be a number >= 1`
	)
	assert(
		type(definition.perSecond) == "number" and definition.perSecond > 0 and definition.perSecond < math.huge,
		`Contract: {name}.perSecond must be a finite number > 0`
	)
	table.freeze(definition)
end

return table.freeze({
	FOLDER = "Net",
	toServer = table.freeze(toServer),
	toClient = table.freeze({
		-- { status, reason?, retryIn?, data? } of the receiving player only.
		"PlayerState",
		-- { mode, opOwned } of the receiving player's auto-clicker.
		"AutoClickState",
		-- { pad = number? } the Training Pad the receiving player is on and
		-- gets the multiplier of (nil: none).
		"PadState",
		-- { id, multiplier, lifetime } a bubble of the receiving player.
		"BubbleSpawned",
		-- {} the player left the pads: their bubbles are gone.
		"BubblesCleared",
		-- { stage = number?, enemies = { { id, kind, position, health,
		-- maxHealth } } } the Stage room the player is in and their horde.
		"StageState",
		-- { kind, auto, damage, hits = { { id, health } } } a strike of the
		-- receiving player hit these enemies (health 0: defeated).
		"EnemiesHit",
		-- { { id, position } } where the receiving player's enemies are now.
		"EnemiesMoved",
		-- { id, action = "windup", duration } an enemy is about to strike.
		"EnemyAction",
		-- { id, from, velocity, lifetime } an enemy's shot, flying straight.
		"ProjectileFired",
		-- { damage, projectile? } the receiving player was hit.
		"PlayerHit",
		-- { health, max, regenerating, dead } the receiving player's health
		-- inside a Stage.
		"HealthState",
		-- { active, cleared = { stage } } the receiving player's run.
		"JourneyState",
		-- { stage, trophies, nextStage? } the receiving player cleared a Stage.
		"StageCleared",
		-- { stage, amount, multiplier } a Return Pad paid the receiving player.
		"TrophiesCollected",
		-- { enemy = { id, kind = "boss", position, health, maxHealth } } the
		-- receiving player's boss appeared.
		"BossSpawned",
		-- { stage, amount } the receiving player defeated a boss and was paid.
		"BossDefeated",
		-- { worlds = { { id, destinations = { { id, kind, index } } } } }
		-- every TELEPORT destination of the map, sent on joining.
		"TeleportCatalog",
		-- { id } the receiving player bought this Brainrot (and equipped it).
		"BrainrotUnlocked",
		-- { egg, pets = { { uid, species, tier, rarity } } } the pets one press
		-- of the receiving player's egg popup gave (1, 3 or 10).
		"PetHatched",
		-- { index?, owned } the egg stand the receiving player's Auto Hatch
		-- works at (nil: off) and whether they own Auto Hatch.
		"AutoHatchState",
		-- { uid, species, tier } the pet the receiving player's fusion made.
		"PetFused",
		-- { name, kind, rarity, item? } someone in the server got a Mythic or
		-- Secret pet or title (kind "pet" or "title"; item nil for a Secret:
		-- it stays secret).
		"LuckyRoll",
		-- { id, rarity, new, best } the title the receiving player rolled
		-- (new: it was not theirs yet; best: it beat all of theirs and was
		-- equipped).
		"TitleRolled",
		-- { on } whether the receiving player's Auto Roll is running.
		"AutoRollState",
		-- { id } the receiving player bought this trail (and wears it).
		"TrailUnlocked",
		-- { source, trophies, potions } the receiving player claimed a reward
		-- (source "login" or a playtime timer's id; Phase 8).
		"RewardClaimed",
		-- { status, trophies?, potions? } the answer to the receiving player's
		-- code: status "ok", "invalid" or "used" (Phase 8).
		"CodeResult",
		-- { key } a paid choice with no free access and no credit: the client
		-- opens Roblox's purchase window for it (Phase 9).
		"BuyPrompt",
		-- { key } a Robux purchase of the receiving player was given (Phase 9).
		"Purchased",
		-- { on, owned } Auto Rebirth (Game Pass, Phase 9).
		"AutoRebirthState",
		-- { owned = { key } } the Game Passes the receiving player has now
		-- (Phase 9): on joining, when one is bought, and when a tester turns
		-- TestPaid on or off.
		"Passes",
		-- { kind, seconds, left } the receiving player got a potion (Phase 8):
		-- `seconds` added, `left` now in total.
		"PotionGranted",
		-- { boards = { { id, entries = { { u = userId, n = name, s = score } } } } }
		-- the tops of the ranking boards (Phase 10): every few minutes and on
		-- joining.
		"Rankings",
		-- { status } the answer to the receiving player's FEEDBACK message
		-- (Phase 10): "ok", "short", "long", "words", "today", "busy" or
		-- "error".
		"FeedbackResult",
	}),
})
