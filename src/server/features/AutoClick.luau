--!strict
--[[
	The auto-clickers, run by the server: while a player's mode is "free" or
	"op", the server adds clicks at that mode's rate (Balance.autoClick), each
	worth the same as a click by hand (Stats.clickGain). They add to the
	player's own clicks. Only one mode at a time; every player starts OFF and
	the mode is never saved.

	Like any click, auto clicks count only while the data may change (status
	"ready"): while loading or paused they are dropped, never credited later.

	The client asks with SetAutoClick(mode); the server checks "op" against
	Entitlements and answers with AutoClickState { mode, opOwned }.

	Dependencies are injected so tests can drive it without Roblox services:
	  net            { on(name, handler), send(name, player, payload) }
	  playerData     { update(player, mutator) -> boolean }
	  entitlements   { has(player, name) -> boolean }
	  onHeartbeat    (callback(dt)) -> ()  called every frame
	  onPlayerLeft   (callback(player)) -> ()
	  activePad      (player) -> pad number?  where the player stands (optional)
	  friendsOf      (player) -> number   friends here (Phase 10; optional: none)
	  log            (message)  reports a player's failure (optional: warn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pacer = require(ReplicatedStorage.Shared.core.Pacer)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Mode = "off" | "free" | "op"

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read entitlements: {
		read has: (player: Player, entitlement: string) -> boolean,
	},
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read activePad: ((player: Player) -> number?)?,
	read friendsOf: ((player: Player) -> number)?,
	read log: ((message: string) -> ())?,
}

-- After a stall, at most this much time is turned into clicks at once.
local MAX_STEP = 1

local AutoClick = {}

local RATES: { [string]: number } = {
	free = Balance.autoClick.free.perSecond,
	op = Balance.autoClick.op.perSecond,
}
for mode, rate in RATES do
	assert(
		type(rate) == "number" and rate > 0 and rate < math.huge,
		`Balance.autoClick.{mode}.perSecond must be a finite number > 0`
	)
end

function AutoClick.new(dependencies: Dependencies)
	local playerData = dependencies.playerData
	local activePad: (player: Player) -> number? = dependencies.activePad
		or function(_player: Player): number?
			return nil
		end
	local entitlements = dependencies.entitlements
	-- Only players with a mode on are here.
	local running: { [Player]: { mode: Mode, pacer: Pacer.Pacer } } = {}

	-- One player's error never stops the others' auto-clickers.
	local guard = PerPlayer.new("auto click", dependencies.log or warn)

	local feature = {}

	local function opOwned(player: Player): boolean
		return entitlements.has(player, "opAuto")
	end

	local function report(player: Player)
		local entry = running[player]
		dependencies.net.send("AutoClickState", player, {
			mode = if entry then entry.mode else "off",
			opOwned = opOwned(player),
		})
	end

	-- Sets a player's mode; returns the mode in effect afterwards.
	function feature.setMode(player: Player, requested: Mode): Mode
		local mode: Mode = if requested == "op" and not opOwned(player) then "off" else requested
		local rate = RATES[mode]
		if rate == nil then -- "off"
			running[player] = nil
		else
			local entry = running[player]
			if not entry or entry.mode ~= mode then
				running[player] = { mode = mode, pacer = Pacer.new(rate, MAX_STEP) }
			end
		end
		report(player)
		return mode
	end

	function feature.modeOf(player: Player): Mode
		local entry = running[player]
		return if entry then entry.mode else "off"
	end

	-- Advances every running auto-clicker by dt seconds.
	function feature.step(dt: number)
		for player, entry in running do
			local due = entry.pacer.step(dt)
			if due > 0 then
				-- One update for all the clicks due now. Refused (not ready):
				-- they are simply lost, like hand clicks.
				guard.run(player, function()
					local pad = activePad(player)
					local friendsOf = dependencies.friendsOf
					local friends = if friendsOf then friendsOf(player) else nil
					playerData.update(player, function(draft: any)
						Stats.addClicks(draft, due, pad, friends)
					end, Stats.SECTIONS)
				end)
			end
		end
	end

	function feature.init()
		dependencies.net.on("SetAutoClick", function(player: Player, mode: Mode)
			feature.setMode(player, mode)
		end)
		dependencies.onPlayerLeft(function(player: Player)
			running[player] = nil
		end)
	end

	function feature.start()
		dependencies.onHeartbeat(feature.step)
	end

	return table.freeze(feature)
end

return table.freeze(AutoClick)
