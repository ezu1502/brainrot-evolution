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
	A Power is a number or its text ("400000", "4e5", "1.5e30").

	Dependencies are injected so tests can drive it:
	  playerData    { update(player, mutator) -> boolean, freeze(player) -> boolean }
	  entitlements  { has(player, name) -> boolean }
	  onPlayer      (callback(player))   every player, present and joining
	  log           (message)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Dependencies = {
	read playerData: {
		read update: (player: Player, mutator: (draft: any) -> ()) -> boolean,
		read freeze: (player: Player) -> boolean,
	},
	read entitlements: {
		read has: (player: Player, entitlement: string) -> boolean,
	},
	read onPlayer: (callback: (player: Player) -> ()) -> (),
	read log: (message: string) -> (),
}

local TestTools = {}

TestTools.POWER = "TestPower"
TestTools.REBIRTHS = "TestRebirths"
TestTools.HIGHEST_STAGE = "TestHighestStage"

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
	local function apply(player: Player, what: string, mutator: (draft: any) -> ()): boolean
		if not allowed(player) then
			dependencies.log(`[TestTools] refused for {player.Name}: not the test experience`)
			return false
		end
		if not dependencies.playerData.freeze(player) then
			dependencies.log(`[TestTools] {player.Name} has no data session yet`)
			return false
		end
		if not dependencies.playerData.update(player, mutator) then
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
		end)
	end

	return table.freeze(feature)
end

return table.freeze(TestTools)
