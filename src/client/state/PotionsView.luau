--!strict
--[[
	What the potion pills on the HUD show (Phase 8, board 25). Pure, so it
	is tested without a screen.

	The server takes time off the potions every few seconds; in between, the
	client counts down from the last data it got, so the clocks tick every
	second.

	  PotionsView.active(data, elapsed) -> { { kind, factor, left } }
	      the potions still running `elapsed` seconds after that data, in
	      Balance order
	  PotionsView.clock(seconds) -> "12:30" / "1:02:05"
	  PotionsView.granted(kind, seconds) -> "Luck Potion! x2 Luck +5:00"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Potions = require(ReplicatedStorage.Shared.rules.Potions)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Active = { kind: string, factor: number, left: number }

local PotionsView = {}

local rules = Potions.default

function PotionsView.active(data: any, elapsed: number): { Active }
	local list: { Active } = {}
	for _, kind in rules.kinds() do
		local left = Stats.potionSecondsOf(data, kind) - math.max(0, elapsed)
		if left > 0 then
			table.insert(list, { kind = kind, factor = rules.factorOf(kind), left = left })
		end
	end
	return list
end

function PotionsView.clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	local hours = whole // 3600
	local minutes = (whole % 3600) // 60
	local rest = whole % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

function PotionsView.granted(kind: string, seconds: number): string
	local text = Labels.potions
	local factor = if rules.has(kind) then rules.factorOf(kind) else 1
	return string.format(
		text.granted,
		(text.names :: { [string]: string })[kind] or kind,
		NumberFormat.short(BigNum.fromNumber(factor)),
		(text.boosts :: { [string]: string })[kind] or kind,
		PotionsView.clock(seconds)
	)
end

return table.freeze(PotionsView)
