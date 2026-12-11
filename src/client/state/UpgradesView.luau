--!strict
--[[
	What the Upgrades panel shows, from the player's data: one row per
	Upgrade, in Balance's order. Pure, so it is tested without a screen; the
	panel only draws it.

	  UpgradesView.of(data, status, rules?) -> View
	  UpgradesView.valueText(id, value) -> string   "1.3x", "0.55s", "x1.04M"

	A row's state:
	  buy    the next level can be bought now
	  poor   not enough Trophies
	  max    at its last level
	  wait   the data cannot change right now (loading, paused...)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Upgrades = require(ReplicatedStorage.Shared.rules.Upgrades)

export type State = "buy" | "poor" | "max" | "wait"

export type Row = {
	id: string,
	name: string,
	description: string,
	level: number,
	maxLevel: number,
	now: string,
	next: string?, -- nil at the last level
	price: BigNum.BigNum?, -- nil at the last level
	state: State,
}

export type View = {
	trophies: BigNum.BigNum,
	rows: { Row },
}

local TEXT = Labels.upgrades

local UpgradesView = {}

function UpgradesView.valueText(id: string, value: number): string
	local item = (TEXT.items :: any)[id]
	if item == nil then
		return NumberFormat.short(BigNum.fromNumber(value))
	end
	if item.short then
		return string.format(item.value, NumberFormat.short(BigNum.fromNumber(value)))
	end
	if string.find(item.value, "%d", 1, true) then
		return string.format(item.value, math.round(value))
	end
	return string.format(item.value, value)
end

function UpgradesView.of(data: any, status: string?, rules: Upgrades.Rules?): View
	local upgrades = rules or Upgrades.default
	local trophies = Stats.trophiesOf(data)
	local ready = status == "ready"
	local rows: { Row } = {}
	for _, id in upgrades.ids() do
		local item = (TEXT.items :: any)[id]
		local maxLevel = upgrades.maxLevel(id)
		local level = math.min(Stats.upgradeLevelOf(data, id), maxLevel)
		local price = upgrades.costOf(id, level)
		local state: State
		if price == nil then
			state = "max"
		elseif not ready then
			state = "wait"
		elseif BigNum.gte(trophies, price) then
			state = "buy"
		else
			state = "poor"
		end
		table.insert(rows, {
			id = id,
			name = if item then item.name else id,
			description = if item then item.description else "",
			level = level,
			maxLevel = maxLevel,
			now = UpgradesView.valueText(id, upgrades.valueAt(id, level)),
			next = if price then UpgradesView.valueText(id, upgrades.valueAt(id, level + 1)) else nil,
			price = price,
			state = state,
		})
	end
	return { trophies = trophies, rows = rows }
end

return table.freeze(UpgradesView)
