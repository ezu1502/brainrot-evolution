--!strict
--[[
	What the Rebirth panel and the HUD badge show, computed from what is on
	screen. Pure: no Instances, so it is tested on its own.

	  RebirthView.of(shownPower, data, status) -> View
	  RebirthView.percentText(progress)        -> "43%"

	The progress follows the shown Power (with predicted clicks), so it moves
	with the HUD. `ready` follows the SERVER's Power instead: the button only
	turns on when the server will accept the Rebirth, never on a predicted
	click the server has not counted yet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Progression = require(ReplicatedStorage.Shared.rules.Progression)
local Rebirth = require(ReplicatedStorage.Shared.rules.Rebirth)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type View = {
	rebirths: number,
	nextRebirths: number,
	multiplier: BigNum.BigNum, -- from the Rebirths done
	nextMultiplier: BigNum.BigNum, -- after the next Rebirth
	level: number, -- of the shown Power
	requiredLevel: number,
	progress: number, -- 0..1 of the shown Power towards the next Rebirth
	ready: boolean, -- the server would accept a Rebirth now
}

local RebirthView = {}

function RebirthView.of(shownPower: BigNum.BigNum, data: any, status: string?): View
	local rules = Rebirth.default
	local rebirths = Stats.rebirthsOf(data)
	return {
		rebirths = rebirths,
		nextRebirths = rebirths + 1,
		multiplier = rules.multiplierOf(rebirths),
		nextMultiplier = rules.multiplierOf(rebirths + 1),
		level = Progression.default.levelOf(shownPower),
		requiredLevel = rules.requiredLevel(rebirths),
		progress = rules.progressOf(shownPower, rebirths),
		ready = status == "ready" and rules.canRebirth(Stats.powerOf(data), rebirths),
	}
end

-- Whole percent, rounded down: "100%" only when really there.
function RebirthView.percentText(progress: number): string
	return `{math.floor(math.clamp(progress, 0, 1) * 100)}%`
end

return table.freeze(RebirthView)
