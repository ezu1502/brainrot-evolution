--!strict
--[[
	Which Training Pad each player is on, decided by the server from where the
	character is: the client never says it. About 10 times a second, each
	character is tested against the zone box of every pad; the active pad is
	the best one it is inside AND has the Rebirths for. A locked pad gives
	nothing. Only one pad is active at a time. Not saved.

	While on an active pad the player also gains Power without doing anything:
	Balance.padPassive.perSecond clicks a second, each worth a click on that
	pad (Stats.clickGain). It adds to hand clicks and auto-clickers.

	Click and AutoClick ask activeOf(player); the client is told with PadState
	whenever it changes, so its prediction uses the same multiplier.

	A character is moved by its own client in Roblox, so a cheater could
	teleport onto a pad; only pads already unlocked count, so that saves the
	walk and nothing more.

	Dependencies are injected so tests can run it without a world:
	  net           { send(name, player, payload) }
	  playerData    { get(player) -> data?, update(player, mutator) -> boolean }
	  pads          () -> { { index, zone: CFrame, size: Vector3 } }
	  players       () -> { Player }
	  positionOf    (player) -> Vector3?   nil with no living character
	  onHeartbeat   (callback(dt))
	  onPlayerLeft  (callback(player))
	  friendsOf     (player) -> number   friends here (Phase 10; optional: none)
	  log           (message)  reports a player's failure (optional: warn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pacer = require(ReplicatedStorage.Shared.core.Pacer)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type PadZone = { index: number, zone: CFrame, size: Vector3 }

export type Dependencies = {
	read net: {
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read pads: () -> { PadZone },
	read players: () -> { Player },
	read positionOf: (player: Player) -> Vector3?,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read friendsOf: ((player: Player) -> number)?,
	read log: ((message: string) -> ())?,
}

local CHECKS_PER_SECOND = 10
-- After a stall, at most this much time is turned into passive clicks.
local MAX_PASSIVE_STEP = 1

local TrainingPads = {}

function TrainingPads.new(dependencies: Dependencies)
	local rules = Pads.default
	local active: { [Player]: number } = {}
	local passive: { [Player]: Pacer.Pacer } = {}
	-- One check at a time is enough after a stall, hence the short max step.
	local pacer = Pacer.new(CHECKS_PER_SECOND, 1 / CHECKS_PER_SECOND)

	-- One player's error never stops the others' pads.
	local checkGuard = PerPlayer.new("pad check", dependencies.log or warn)
	local passiveGuard = PerPlayer.new("pad passive Power", dependencies.log or warn)

	local feature = {}

	local function findPad(player: Player, zones: { PadZone }): number?
		local data = dependencies.playerData.get(player)
		local position = dependencies.positionOf(player)
		if data == nil or position == nil then
			return nil
		end
		local rebirths = Stats.rebirthsOf(data)
		local best: number? = nil
		for _, pad in zones do
			if
				rules.isUnlocked(pad.index, rebirths)
				and (best == nil or pad.index > best)
				and Pads.contains(pad.zone, pad.size, position)
			then
				best = pad.index
			end
		end
		return best
	end

	-- Looks at every player now; tells the ones whose pad changed.
	function feature.check()
		local zones = dependencies.pads()
		for _, player in dependencies.players() do
			checkGuard.run(player, function()
				local pad = findPad(player, zones)
				if pad == active[player] then
					return
				end
				active[player] = pad :: any
				if pad == nil then
					passive[player] = nil
				elseif not passive[player] then
					passive[player] = Pacer.new(Balance.padPassive.perSecond, MAX_PASSIVE_STEP)
				end
				dependencies.net.send("PadState", player, { pad = pad })
			end)
		end
	end

	-- Gives the passive Power of dt seconds to everyone on a pad.
	function feature.step(dt: number)
		for player, passivePacer in passive do
			local due = passivePacer.step(dt)
			if due > 0 then
				passiveGuard.run(player, function()
					local pad = active[player]
					local friendsOf = dependencies.friendsOf
					local friends = if friendsOf then friendsOf(player) else nil
					-- Refused (not ready): lost, like any click.
					dependencies.playerData.update(player, function(draft: any)
						Stats.addClicks(draft, due, pad, friends)
					end, Stats.SECTIONS)
				end)
			end
		end
	end

	function feature.activeOf(player: Player): number?
		return active[player]
	end

	function feature.init()
		dependencies.onPlayerLeft(function(player: Player)
			active[player] = nil
			passive[player] = nil
		end)
	end

	function feature.start()
		dependencies.onHeartbeat(function(dt: number)
			if pacer.step(dt) > 0 then
				feature.check()
			end
			feature.step(dt)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(TrainingPads)
