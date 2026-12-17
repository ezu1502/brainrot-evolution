--!strict
--[[
	What a Training Pad shows to the local player, and the passive gain shown
	beside the Power. Pure: no Instances, so it is tested on its own.

	  PadView.of(index, rebirths) -> View?     nil for a pad not in the table
	  PadView.rateText(data, pad, friends?) -> "+36/s"   passive Power per
	                                 second on it (friends here: Phase 10)
	  PadView.textRect(point, extent, fieldOfView, viewportHeight, margin?) -> Rect?
	      where a floating text of `extent` studs is on screen, grown by
	      `margin` pixels on every side
	  PadView.faded(texts, limits) -> { [key]: true }
	      which texts to fade so overlapping ones stay readable. The higher
	      rank wins: the best pad (never fades), then the pad the player is
	      on (fades only to let the best show); among the others, the nearer
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type View = {
	unlocked: boolean,
	best: boolean, -- the best pad this player has unlocked
	multiplierText: string, -- "X3 POWER"
	rebirthsText: string, -- "2 Rebirths"
}

local PadView = {}

local function short(value: number): string
	return NumberFormat.short(BigNum.fromNumber(value))
end

function PadView.of(index: number, rebirths: number): View?
	local rules = Pads.default
	local required = rules.requiredRebirths(index)
	if required == nil then
		return nil
	end
	-- The pad's own multiplier, whether or not this player has unlocked it.
	local multiplier = rules.multiplierFor(index, required)
	return {
		unlocked = rules.isUnlocked(index, rebirths),
		best = rules.bestUnlocked(rebirths) == index,
		multiplierText = string.format(Labels.pad.multiplier, NumberFormat.short(multiplier)),
		rebirthsText = string.format(Labels.pad.rebirths, short(required)),
	}
end

function PadView.rateText(data: any, pad: number, friends: number?): string
	local perSecond = BigNum.mul(Stats.clickGain(data, pad, friends), BigNum.fromNumber(Balance.padPassive.perSecond))
	return string.format(Labels.pad.rate, NumberFormat.short(perSecond))
end

PadView.RANK = table.freeze({ other = 0, standingOn = 1, best = 2 })

export type Text = {
	key: any,
	rect: Rect, -- on screen
	distance: number, -- from the camera
	rank: number, -- PadView.RANK: who wins an overlap
	faded: boolean, -- as it is now
}

-- Overlap (a share of the smaller text) that fades a text, and the smaller
-- one it takes to stay faded, so a text at the limit does not flicker.
export type Limits = { read toFade: number, read toStayFaded: number }

-- point: camera:WorldToViewportPoint of the text's centre (Z is the depth).
-- nil when it is behind the camera.
function PadView.textRect(
	point: Vector3,
	extent: Vector2,
	fieldOfView: number,
	viewportHeight: number,
	margin: number?
): Rect?
	if point.Z <= 0 then
		return nil
	end
	local pixelsPerStud = viewportHeight / (2 * point.Z * math.tan(math.rad(fieldOfView) / 2))
	local spill = margin or 0
	local half = extent * pixelsPerStud / 2 + Vector2.new(spill, spill)
	return Rect.new(point.X - half.X, point.Y - half.Y, point.X + half.X, point.Y + half.Y)
end

local function overlap(a: Rect, b: Rect): number
	local width = math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X)
	local height = math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y)
	if width <= 0 or height <= 0 then
		return 0
	end
	return width * height / math.max(1e-6, math.min(a.Width * a.Height, b.Width * b.Height))
end

function PadView.faded(texts: { Text }, limits: Limits): { [any]: boolean }
	local order = table.clone(texts)
	table.sort(order, function(a: Text, b: Text): boolean
		if a.rank ~= b.rank then
			return a.rank > b.rank
		end
		return a.distance < b.distance
	end)
	local result: { [any]: boolean } = {}
	local clear: { Text } = {} -- the texts that stay opaque
	for _, text in order do
		local limit = if text.faded then limits.toStayFaded else limits.toFade
		local covered = false
		for _, winner in clear do
			-- A ranked text gives way only to a higher rank.
			local beats = winner.rank > text.rank or text.rank == PadView.RANK.other
			if beats and overlap(text.rect, winner.rect) > limit then
				covered = true
				break
			end
		end
		if covered then
			result[text.key] = true
		else
			table.insert(clear, text)
		end
	end
	return result
end

return table.freeze(PadView)
