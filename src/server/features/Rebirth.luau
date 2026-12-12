--!strict
--[[
	The Rebirth: the client only asks, the server checks the requirement
	(Shared.rules.Rebirth) and applies it: Power back to zero, one more Rebirth.
	One Rebirth per request; Levels above the requirement are lost.

	Like the click, it happens only while the player's data may change
	(status "ready"); otherwise the request is dropped, not queued. It is
	also refused while the player is on a run through the Stages (decided
	2026-12-08).

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler) }
	  playerData  { get(player) -> data?, update(player, mutator) -> boolean }
	  blocked     (player) -> boolean   true while on a run (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local RebirthRules = require(ReplicatedStorage.Shared.rules.Rebirth)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read blocked: ((player: Player) -> boolean)?,
}

local Rebirth = {}

function Rebirth.new(dependencies: Dependencies)
	local playerData = dependencies.playerData
	local rules = RebirthRules.default

	local function allowed(data: any): boolean
		return rules.canRebirth(Stats.powerOf(data), Stats.rebirthsOf(data))
	end

	local function apply(draft: any)
		-- Checked again on the draft: get and update run with nothing in
		-- between, so this only guards against a future change breaking that.
		assert(allowed(draft), "Rebirth requirement not met")
		Stats.setPower(draft, BigNum.ZERO)
		Stats.setRebirths(draft, Stats.rebirthsOf(draft) + 1)
	end

	local feature = {}

	-- Applies one Rebirth if allowed; returns whether it happened.
	function feature.rebirth(player: Player): boolean
		local blocked = dependencies.blocked
		if blocked and blocked(player) then
			return false
		end
		local data = playerData.get(player)
		if data == nil or not allowed(data) then
			return false
		end
		return playerData.update(player, apply, Stats.SECTIONS)
	end

	function feature.init()
		dependencies.net.on("Rebirth", function(player: Player)
			feature.rebirth(player)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Rebirth)
