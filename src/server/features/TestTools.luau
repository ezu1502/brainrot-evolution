--!strict
--[[
	Test tools: set a player's Power or Rebirths at once, to try high Stages
	without hours of training. Only where Entitlements grants "testTools"
	(the test experience); anywhere else they do nothing.

	NEVER SAVED (decided 2026-12-08): the first use freezes the player's data
	session (PlayerData.freeze): saves keep the lock but write nothing, so the
	stored record stays as it was before, and everything in that session is
	dropped when the player leaves.

	How to use, during Play, in the Command Bar on the SERVER side:
	  game.Players:GetPlayers()[1]:SetAttribute("TestPower", "4e5")
	  game.Players:GetPlayers()[1]:SetAttribute("TestRebirths", 8)
	  game.Players:GetPlayers()[1]:SetAttribute("TestHighestStage", 6)
	  game.Players:GetPlayers()[1]:SetAttribute("TestTrophies", "1e6")
	  game.Players:GetPlayers()[1]:SetAttribute("TestUpgrade", "damage=5, moveSpeed=12")
	  game.Players:GetPlayers()[1]:SetAttribute("TestPotion", "luck=300")
	  game.Players:GetPlayers()[1]:SetAttribute("TestReward", "every60=3590")
	  game.Players:GetPlayers()[1]:SetAttribute("TestReward", "login=yesterday")
	  game.Players:GetPlayers()[1]:SetAttribute("TestQuest", "enemies=50")
	  game.Players:GetPlayers()[1]:SetAttribute("TestBuy", "opAuto")
	  game.Players:GetPlayers()[1]:SetAttribute("TestPaid", true)
	  game.Players:GetPlayers()[1]:SetAttribute("TestFriends", 3)
	  game.Players:GetPlayers()[1]:SetAttribute("TestFeedback", "reset")
	A Power or a Trophy count is a number or its text ("400000", "4e5",
	"1.5e30"). TestUpgrade is one or more "id=level" separated by commas (ids
	in Balance.upgrades; each level kept within 0..its maximum). TestPotion
	is "kind=seconds" (kinds in Balance.potions) and gives that potion as the
	game would (Phase 8), POTION_DELAY seconds later (time to switch Studio
	back to the client view and see the notice); it then clears itself, so
	the same command works again. TestReward sets a playtime timer's seconds
	("every60=3590") or pretends the last login claim was yesterday
	("login=yesterday": today continues the streak) or longer ago
	("login=missed": today starts over at day 1). TestQuest counts
	"counter=amount" for the quests as the game would (Phase 8). TestBuy
	simulates buying a Game Pass or a product (a key of
	Shared.config.Products) by the game's own purchase path (Phase 9: the
	real products exist only in the public game). TestPaid (true) turns the
	test experience's free access off for that player, to see the paid game;
	Entitlements reads it. TestFriends pretends that many friends are
	playing in the server (Phase 10: Studio's test players are nobody's
	friends); setting it back to nil uses the real ones again. TestFeedback
	"reset" lets the player send another FEEDBACK message today (Phase 10).

	Set each attribute ONCE per command: Roblox reports attribute changes
	after the command ends, so setting the same one twice in a command only
	applies the last value. That is why TestUpgrade takes a list.

	Dependencies are injected so tests can drive it:
	  playerData    { update(player, mutator) -> boolean, freeze(player) -> boolean }
	  entitlements  { has(player, name) -> boolean }
	  onPlayer      (callback(player))   every player, present and joining
	  log           (message)
	  grantPotion   (player, kind, seconds) -> boolean   (optional) the game's
	                way of giving a potion
	  countQuest    (player, counter, amount) -> boolean   (optional) the
	                game's way of counting for the quests
	  testBuy       (player, key) -> boolean   (optional) the game's way of
	                giving a purchase
	  setFriends    (player, count?) -> ()   (optional) pretend friends here
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Upgrades = require(ReplicatedStorage.Shared.rules.Upgrades)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)

export type Dependencies = {
	read playerData: {
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
		read freeze: (player: Player) -> boolean,
	},
	read entitlements: {
		read has: (player: Player, entitlement: string) -> boolean,
	},
	read onPlayer: (callback: (player: Player) -> ()) -> (),
	read log: (message: string) -> (),
	read grantPotion: ((player: Player, kind: string, seconds: number) -> boolean)?,
	read countQuest: ((player: Player, counter: string, amount: number) -> boolean)?,
	read testBuy: ((player: Player, key: string) -> boolean)?,
	read setFriends: ((player: Player, count: number?) -> ())?,
}

local TestTools = {}

TestTools.POWER = "TestPower"
TestTools.REBIRTHS = "TestRebirths"
TestTools.HIGHEST_STAGE = "TestHighestStage"
TestTools.TROPHIES = "TestTrophies"
TestTools.UPGRADE = "TestUpgrade"
TestTools.POTION = "TestPotion"
TestTools.POTION_DELAY = 3
TestTools.REWARD = "TestReward"
TestTools.QUEST = "TestQuest"
TestTools.BUY = "TestBuy"
TestTools.FRIENDS = "TestFriends"
TestTools.FEEDBACK = "TestFeedback"

-- A Power from a number or its text; nil when it is not one.
function TestTools.parsePower(value: unknown): BigNum.BigNum?
	if type(value) == "number" then
		if value ~= value or value < 0 or value == math.huge then
			return nil
		end
		return BigNum.fromNumber(value)
	end
	if type(value) ~= "string" then
		return nil
	end
	local plain = tonumber(value)
	if plain and plain == plain and plain >= 0 and plain < math.huge then
		return BigNum.fromNumber(plain)
	end
	-- Beyond plain numbers: mantissa and exponent, e.g. "1.5e400".
	local mantissa, exponent = string.match(value, "^(%d+%.?%d*)[eE](%d+)$")
	local m, e = tonumber(mantissa), tonumber(exponent)
	if m and e and e % 1 == 0 and e <= BigNum.MAX_EXPONENT then
		return BigNum.new(m, e)
	end
	return nil
end

function TestTools.new(dependencies: Dependencies)
	local feature = {}

	local function allowed(player: Player): boolean
		return dependencies.entitlements.has(player, "testTools")
	end

	-- Applies a change after freezing the session; returns whether it did.
	local function apply(player: Player, what: string, mutator: (draft: any) -> (), sections: { string }?): boolean
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		if not dependencies.playerData.update(player, mutator, sections or Stats.SECTIONS) then
			dependencies.log(`[TestTools] {player.Name}'s data cannot change right now`)
			return false
		end
		dependencies.log(`[TestTools] {what} for {player.Name}. This session will NOT be saved.`)
		return true
	end

	function feature.setPower(player: Player, value: unknown): boolean
		local power = TestTools.parsePower(value)
		if power == nil then
			dependencies.log(`[TestTools] not a Power: {tostring(value)}`)
			return false
		end
		return apply(player, `Power set to {BigNum.serialize(power)}`, function(draft: any)
			Stats.setPower(draft, power)
		end)
	end

	function feature.setRebirths(player: Player, value: unknown): boolean
		local count = tonumber(value)
		if count == nil or count < 0 or count % 1 ~= 0 or count >= 2 ^ 53 then
			dependencies.log(`[TestTools] not a Rebirth count: {tostring(value)}`)
			return false
		end
		return apply(player, `Rebirths set to {count}`, function(draft: any)
			Stats.setRebirths(draft, count)
		end)
	end

	function feature.setHighestStage(player: Player, value: unknown): boolean
		local stage = tonumber(value)
		if stage == nil or stage < 0 or stage % 1 ~= 0 or stage >= 2 ^ 53 then
			dependencies.log(`[TestTools] not a Stage: {tostring(value)}`)
			return false
		end
		return apply(player, `highest Stage cleared set to {stage}`, function(draft: any)
			Stats.setHighestStageCleared(draft, stage)
		end)
	end

	function feature.setTrophies(player: Player, value: unknown): boolean
		local trophies = TestTools.parsePower(value)
		if trophies == nil then
			dependencies.log(`[TestTools] not a Trophy count: {tostring(value)}`)
			return false
		end
		return apply(player, `Trophies set to {BigNum.serialize(trophies)}`, function(draft: any)
			Stats.setTrophies(draft, trophies)
		end)
	end

	-- "id=level, id=level": all or nothing.
	function feature.setUpgrade(player: Player, value: unknown): boolean
		local rules = Upgrades.default
		local levels: { { id: string, level: number } } = {}
		local text = if type(value) == "string" then value else ""
		for part in string.gmatch(text, "[^,;]+") do
			local id, number = string.match(part, "^%s*([%w_]+)%s*=%s*(%d+)%s*$")
			local level = tonumber(number)
			if id == nil or level == nil or not rules.has(id) then
				dependencies.log(`[TestTools] not "id=level" with a known Upgrade: {part}`)
				return false
			end
			table.insert(levels, { id = id, level = math.min(level, rules.maxLevel(id)) })
		end
		if #levels == 0 then
			dependencies.log(`[TestTools] not "id=level": {tostring(value)}`)
			return false
		end
		local said = {}
		for _, entry in levels do
			table.insert(said, `{entry.id}={entry.level}`)
		end
		return apply(player, `Upgrades set ({table.concat(said, ", ")})`, function(draft: any)
			for _, entry in levels do
				Stats.setUpgradeLevel(draft, entry.id, entry.level)
			end
		end)
	end

	-- "timerId=seconds", "login=yesterday" or "login=missed".
	function feature.setReward(player: Player, value: unknown): boolean
		local text = if type(value) == "string" then value else ""
		local key, setting = string.match(text, "^%s*([%w_]+)%s*=%s*([%w%.]+)%s*$")
		local rules = Rewards.default
		if key == "login" and (setting == "yesterday" or setting == "missed") then
			local today = rules.dayOf(os.time())
			local last = if setting == "yesterday" then today - 1 else today - 2
			return apply(player, `last login claim set to {setting}`, function(draft: any)
				draft.rewards.login.last = last
			end, Stats.REWARD_SECTIONS)
		end
		local seconds = tonumber(setting)
		local timer = if key then rules.timer(key) else nil
		if timer == nil or seconds == nil or seconds < 0 then
			dependencies.log(`[TestTools] not "timerId=seconds" or "login=yesterday|missed": {tostring(value)}`)
			return false
		end
		local capped = math.min(seconds, timer.every)
		return apply(player, `timer {timer.id} set to {capped}s`, function(draft: any)
			draft.rewards.timers[timer.id] = capped
		end, Stats.REWARD_SECTIONS)
	end

	-- A key of Shared.config.Products: bought, as the game would give it.
	-- "reset": another FEEDBACK message may be sent today.
	function feature.resetFeedback(player: Player, value: unknown): boolean
		if value ~= "reset" then
			dependencies.log(`[TestTools] TestFeedback takes "reset": {tostring(value)}`)
			return false
		end
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		dependencies.playerData.update(player, function(draft: any)
			Stats.setFeedbackLast(draft, -1)
		end, { "feedback" })
		dependencies.log(`[TestTools] {player.Name} may send feedback again. This session will NOT be saved.`)
		return true
	end

	-- A number of pretend friends (0 to 100); nil: the real ones again.
	function feature.setFriends(player: Player, value: unknown): boolean
		local set = dependencies.setFriends
		if set == nil then
			return false
		end
		if value == nil then
			set(player, nil)
			dependencies.log(`[TestTools] real friends again for {player.Name}`)
			return true
		end
		local count = if type(value) == "number" and value == value then value else nil
		if count == nil or count < 0 or count > 100 or count % 1 ~= 0 then
			dependencies.log(`[TestTools] not a number of friends (0 to 100): {tostring(value)}`)
			return false
		end
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		set(player, count)
		dependencies.log(`[TestTools] {count} pretend friends for {player.Name}. This session will NOT be saved.`)
		return true
	end

	function feature.buy(player: Player, value: unknown): boolean
		local key = if type(value) == "string" then string.match(value, "^%s*([%w_]+)%s*$") else nil
		local buy = dependencies.testBuy
		if key == nil or buy == nil then
			dependencies.log(`[TestTools] not a product key: {tostring(value)}`)
			return false
		end
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		if not buy(player, key) then
			dependencies.log(`[TestTools] {key} could not be bought (unknown, or nothing to give yet)`)
			return false
		end
		dependencies.log(`[TestTools] {key} bought (simulated) for {player.Name}. This session will NOT be saved.`)
		return true
	end

	-- "counter=amount": counted for the quests, as the game would.
	function feature.countQuest(player: Player, value: unknown): boolean
		local text = if type(value) == "string" then value else ""
		local counter, number = string.match(text, "^%s*([%w_]+)%s*=%s*(%d+)%s*$")
		local amount = tonumber(number)
		local count = dependencies.countQuest
		if counter == nil or amount == nil or amount <= 0 or count == nil then
			dependencies.log(`[TestTools] not "counter=amount": {tostring(value)}`)
			return false
		end
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		if not count(player, counter, amount) then
			return false
		end
		dependencies.log(`[TestTools] quests: {counter} +{amount} for {player.Name}. This session will NOT be saved.`)
		return true
	end

	-- "kind=seconds": the potion, as the game gives it.
	function feature.givePotion(player: Player, value: unknown): boolean
		local text = if type(value) == "string" then value else ""
		local kind, number = string.match(text, "^%s*([%w_]+)%s*=%s*(%d+%.?%d*)%s*$")
		local seconds = tonumber(number)
		local grant = dependencies.grantPotion
		if kind == nil or seconds == nil or seconds <= 0 or grant == nil then
			dependencies.log(`[TestTools] not "kind=seconds": {tostring(value)}`)
			return false
		end
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		if not grant(player, kind, seconds) then
			dependencies.log(`[TestTools] no potion "{kind}" for {player.Name}`)
			return false
		end
		dependencies.log(`[TestTools] {kind} potion +{seconds}s for {player.Name}. This session will NOT be saved.`)
		return true
	end

	function feature.init()
		dependencies.onPlayer(function(player: Player)
			player:GetAttributeChangedSignal(TestTools.POWER):Connect(function()
				local value = player:GetAttribute(TestTools.POWER)
				if value ~= nil then
					feature.setPower(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.REBIRTHS):Connect(function()
				local value = player:GetAttribute(TestTools.REBIRTHS)
				if value ~= nil then
					feature.setRebirths(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.HIGHEST_STAGE):Connect(function()
				local value = player:GetAttribute(TestTools.HIGHEST_STAGE)
				if value ~= nil then
					feature.setHighestStage(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.TROPHIES):Connect(function()
				local value = player:GetAttribute(TestTools.TROPHIES)
				if value ~= nil then
					feature.setTrophies(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.UPGRADE):Connect(function()
				local value = player:GetAttribute(TestTools.UPGRADE)
				if value ~= nil then
					feature.setUpgrade(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.FEEDBACK):Connect(function()
				local value = player:GetAttribute(TestTools.FEEDBACK)
				if value ~= nil then
					player:SetAttribute(TestTools.FEEDBACK, nil) -- the same command works again
					feature.resetFeedback(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.FRIENDS):Connect(function()
				feature.setFriends(player, player:GetAttribute(TestTools.FRIENDS))
			end)
			player:GetAttributeChangedSignal(TestTools.BUY):Connect(function()
				local value = player:GetAttribute(TestTools.BUY)
				if value ~= nil then
					player:SetAttribute(TestTools.BUY, nil) -- the same command works again
					feature.buy(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.QUEST):Connect(function()
				local value = player:GetAttribute(TestTools.QUEST)
				if value ~= nil then
					player:SetAttribute(TestTools.QUEST, nil) -- the same command works again
					feature.countQuest(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.REWARD):Connect(function()
				local value = player:GetAttribute(TestTools.REWARD)
				if value ~= nil then
					player:SetAttribute(TestTools.REWARD, nil) -- the same command works again
					feature.setReward(player, value)
				end
			end)
			player:GetAttributeChangedSignal(TestTools.POTION):Connect(function()
				local value = player:GetAttribute(TestTools.POTION)
				if value ~= nil then
					-- Cleared at once, so the same command can be given again.
					player:SetAttribute(TestTools.POTION, nil)
					task.delay(TestTools.POTION_DELAY, function()
						feature.givePotion(player, value)
					end)
				end
			end)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(TestTools)
