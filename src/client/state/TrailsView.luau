--!strict
--[[
	What the TRAILS panel shows, from the player's data (Phase 7). Pure, so
	it is tested without a screen; the panel only draws it.

	  TrailsView.nameOf(id) -> string
	  TrailsView.screen(data, status) -> Screen
	      worn     the trail worn, with its bonuses (nil: none)
	      groups   one per world, the ladder in Balance order; then the
	               special trails the player owns (a special trail stays
	               hidden until owned, decided 2026-12-12)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Trails = require(ReplicatedStorage.Shared.rules.Trails)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Card = {
	id: string,
	name: string,
	price: BigNum.BigNum?, -- nil: not sold (special)
	multiplier: number,
	titleLuck: number,
	owned: boolean,
	equipped: boolean,
	affordable: boolean,
}

export type Group = { world: number?, cards: { Card } } -- world nil: special

export type Screen = {
	worn: { id: string, name: string, multiplier: number, titleLuck: number }?,
	groups: { Group },
}

local TrailsView = {}

local rules = Trails.default

function TrailsView.nameOf(id: string): string
	return (Labels.trails.names :: { [string]: string })[id] or id
end

function TrailsView.screen(data: any, status: string?): Screen
	local ready = status == "ready"
	local trophies = Stats.trophiesOf(data)
	local wornId = Stats.equippedTrailOf(data)
	local byWorld: { [number]: Group } = {}
	local worlds: { number } = {}
	local special: Group = { world = nil, cards = {} }
	for _, id in rules.list() do
		local trail = rules.trail(id)
		local owned = Stats.ownsTrail(data, id)
		if trail.special and not owned then
			continue -- a secret until owned
		end
		local card: Card = {
			id = id,
			name = TrailsView.nameOf(id),
			price = trail.price,
			multiplier = trail.multiplier,
			titleLuck = trail.titleLuck,
			owned = owned,
			equipped = owned and id == wornId,
			affordable = ready and not owned and trail.price ~= nil and BigNum.gte(trophies, trail.price),
		}
		if trail.special then
			table.insert(special.cards, card)
		else
			local world = trail.world :: number
			if not byWorld[world] then
				byWorld[world] = { world = world, cards = {} }
				table.insert(worlds, world)
			end
			table.insert(byWorld[world].cards, card)
		end
	end
	table.sort(worlds)
	local groups: { Group } = {}
	for _, world in worlds do
		table.insert(groups, byWorld[world])
	end
	if #special.cards > 0 then
		table.insert(groups, special)
	end
	local worn = nil
	if wornId and rules.has(wornId) then
		worn = {
			id = wornId,
			name = TrailsView.nameOf(wornId),
			multiplier = rules.multiplierOf(wornId),
			titleLuck = rules.titleLuckOf(wornId),
		}
	end
	return { worn = worn, groups = groups }
end

-- What decides how the panel looks (redraw only when it changes).
function TrailsView.key(screen: Screen): string
	local parts = { if screen.worn then screen.worn.id else "" }
	for _, group in screen.groups do
		for _, card in group.cards do
			table.insert(parts, `{card.id}:{card.owned and 1 or 0}{card.equipped and 1 or 0}{card.affordable and 1 or 0}`)
		end
	end
	return table.concat(parts, ",")
end

return table.freeze(TrailsView)
