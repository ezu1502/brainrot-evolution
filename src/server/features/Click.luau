--!strict
--[[
	The click: the client only says that the player clicked, the server decides
	what the click is worth and adds it to the Power.

	Before the handler runs, the Net layer has already applied the Click limit
	from Balance (a token bucket per player) and refused any arguments.

	A click counts only while the player's data may change (status "ready").
	While loading, paused by a save failure or leaving, PlayerData refuses the
	update and the click is simply dropped: nothing is queued and nothing is
	credited later.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler) }
	  playerData  { update(player, mutator) -> boolean }
	  activePad   (player) -> pad number?  where the player stands (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
	},
	read playerData: {
		read update: (player: Player, mutator: (draft: any) -> ()) -> boolean,
	},
	read activePad: ((player: Player) -> number?)?,
}

local Click = {}

function Click.new(dependencies: Dependencies)
	local playerData = dependencies.playerData
	local activePad: (player: Player) -> number? = dependencies.activePad
		or function(_player: Player): number?
			return nil
		end

	local feature = {}

	-- Applies one click; returns whether it counted.
	function feature.click(player: Player): boolean
		local pad = activePad(player)
		return playerData.update(player, function(draft: any)
			Stats.setPower(draft, BigNum.add(Stats.powerOf(draft), Stats.clickGain(draft, pad)))
		end)
	end

	function feature.init()
		dependencies.net.on("Click", function(player: Player)
			feature.click(player)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Click)
