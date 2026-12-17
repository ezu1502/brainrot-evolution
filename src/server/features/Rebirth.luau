--!strict
--[[
	The Rebirth: the client only asks, the server checks the requirement
	(Shared.rules.Rebirth) and applies it: Power back to zero, one more Rebirth.
	One Rebirth per request; Levels above the requirement are lost.

	Like the click, it happens only while the player's data may change
	(status "ready"); otherwise the request is dropped, not queued. It is
	also refused while the player is on a run through the Stages (decided
	2026-12-08).

	Auto Rebirth (Game Pass "autoRebirth", Phase 9): SetAutoRebirth(true)
	turns it on for an owner; the server then rebirths by itself every
	autoRebirthEvery seconds whenever it can. Off on every join and when the
	pass is gone; AutoRebirthState tells the client { on, owned }.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload)? }
	  playerData  { get(player) -> data?, update(player, mutator) -> boolean }
	  blocked     (player) -> boolean   true while on a run (optional)
	  entitlements { has(player, name) }   (optional, Auto Rebirth)
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))   (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local RebirthRules = require(ReplicatedStorage.Shared.rules.Rebirth)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: ((name: string, player: Player, payload: unknown) -> ())?,
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read blocked: ((player: Player) -> boolean)?,
	read entitlements: { read has: (player: Player, entitlement: string) -> boolean }?,
	read onHeartbeat: ((callback: (dt: number) -> ()) -> ())?,
	read onPlayerLeft: ((callback: (player: Player) -> ()) -> ())?,
}

local Rebirth = {}

function Rebirth.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("auto rebirth", warn)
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

	-- Auto Rebirth: who has it on.
	local auto: { [Player]: boolean } = {}

	local function owns(player: Player): boolean
		local entitlements = dependencies.entitlements
		return entitlements ~= nil and entitlements.has(player, "autoRebirth")
	end

	local function sendAuto(player: Player)
		local send = dependencies.net.send
		if send then
			send("AutoRebirthState", player, { on = auto[player] == true, owned = owns(player) })
		end
	end

	function feature.setAuto(player: Player, on: boolean): boolean
		if on and not owns(player) then
			sendAuto(player)
			return false
		end
		auto[player] = if on then true else nil
		sendAuto(player)
		return true
	end

	function feature.autoOf(player: Player): boolean
		return auto[player] == true
	end

	function feature.autoTick()
		for player in auto do
			if not owns(player) then
				auto[player] = nil
				sendAuto(player)
			else
				guard.run(player, function()
					feature.rebirth(player)
				end)
			end
		end
	end

	function feature.init()
		dependencies.net.on("Rebirth", function(player: Player)
			feature.rebirth(player)
		end)
		dependencies.net.on("SetAutoRebirth", function(player: Player, on: boolean)
			feature.setAuto(player, on)
		end)
		local onHeartbeat = dependencies.onHeartbeat
		if onHeartbeat then
			local waited = 0
			onHeartbeat(function(dt: number)
				waited += dt
				if waited >= Balance.passes.autoRebirthEvery then
					waited = 0
					feature.autoTick()
				end
			end)
		end
		local onPlayerLeft = dependencies.onPlayerLeft
		if onPlayerLeft then
			onPlayerLeft(function(player: Player)
				auto[player] = nil
			end)
		end
	end

	return table.freeze(feature)
end

return table.freeze(Rebirth)
