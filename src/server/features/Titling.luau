--!strict
--[[
	Titles on the server (Phase 7). The client only asks; the server checks
	everything and decides, each action all or nothing:

	  roll(player)            takes the roll price (Titles.rollPrice), draws a
	                          title with the player's Title Luck
	                          (shared/rules/Draw) and adds it if new (no
	                          duplicates: one already owned only spends the
	                          roll). A new title better than every title the
	                          player had is equipped at once (decided
	                          2026-12-12). Tells the client (TitleRolled:
	                          new, and best when it became the best) and
	                          announces a NEW Mythic or Secret (LuckyRoll).
	  setAutoRoll(player, on) Auto Roll (free): one roll every
	                          Balance.titles.autoRollEvery seconds, with the
	                          panel open or closed. It turns itself off when a
	                          roll fails (not enough Trophies) and is off on
	                          every join (AutoRollState tells the client).
	  equip(player, id)       one owned title; unequip(player) shows none

	The equipped title is published on each player every LOOK_EVERY seconds
	(setTitle: its id, "" for none), so every client can draw everyone's
	title above their head.

	Announcements (decided 2026-12-11) as with pets; a Secret's name is
	hidden. Only a title the player did not have is announced, so Auto Roll
	with high Luck does not repeat the same news.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  random      () -> number in [0, 1)
	  players     () -> { Player }
	  nameOf      (player) -> string    shown in announcements
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))
	  setTitle    (player, id) -> ()    publishes the equipped title
	  rules       Titles rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Draw = require(ReplicatedStorage.Shared.rules.Draw)
local Titles = require(ReplicatedStorage.Shared.rules.Titles)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read random: () -> number,
	read players: () -> { Player },
	read nameOf: (player: Player) -> string,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read setTitle: (player: Player, id: string) -> (),
	read rules: Titles.Rules?,
}

local Titling = {}

Titling.LOOK_EVERY = 1
-- Rarities announced to the whole server.
Titling.ANNOUNCED = table.freeze({ mythic = true, secret = true })

function Titling.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("titles", warn)
	local rules = dependencies.rules or Titles.default
	local playerData = dependencies.playerData

	local function announce(player: Player, rarity: string, id: string)
		if not (Titling.ANNOUNCED :: { [string]: boolean })[rarity] then
			return
		end
		local payload = {
			name = dependencies.nameOf(player),
			kind = "title",
			rarity = rarity,
			item = if rarity == "secret" then nil else id, -- a Secret stays secret
		}
		for _, other in dependencies.players() do
			local data = playerData.get(other)
			if data == nil or Stats.announcementsOn(data) then
				dependencies.net.send("LuckyRoll", other, payload)
			end
		end
	end

	-- The best multiplier among the titles owned (nil: none that counts).
	local function bestOwned(data: any): number?
		local best: number? = nil
		for id in Stats.titlesOf(data) do
			if rules.has(id) then
				local multiplier = rules.multiplierOf(id)
				if best == nil or multiplier > best then
					best = multiplier
				end
			end
		end
		return best
	end

	local feature = {}

	function feature.roll(player: Player): boolean
		local data = playerData.get(player)
		local price = rules.rollPrice()
		if data == nil or BigNum.lt(Stats.trophiesOf(data), price) then
			return false
		end
		local chances = Draw.chances(rules.entries(), Stats.titleLuckOf(data))
		local id = Draw.pick(chances, dependencies.random())
		local isNew, isBest = false, false
		local done = playerData.update(player, function(draft: any)
			assert(BigNum.gte(Stats.trophiesOf(draft), price), "not enough Trophies")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), price))
			isNew = not Stats.ownsTitle(draft, id)
			isBest = false
			if isNew then
				local best = bestOwned(draft)
				Stats.addTitle(draft, id)
				if best == nil or rules.multiplierOf(id) > best then
					isBest = true
					Stats.equipTitle(draft, id)
				end
			end
		end, Stats.TITLE_AND_STATS_SECTIONS)
		if not done then
			return false
		end
		local rarity = rules.title(id).rarity
		dependencies.net.send("TitleRolled", player, { id = id, rarity = rarity, new = isNew, best = isBest })
		if isNew then
			announce(player, rarity, id)
		end
		return true
	end

	-- Auto Roll: the players rolling (none: off).
	local autoRoll: { [Player]: boolean } = {}

	local function sendAutoRoll(player: Player)
		dependencies.net.send("AutoRollState", player, { on = autoRoll[player] == true })
	end

	function feature.setAutoRoll(player: Player, on: boolean): boolean
		if type(on) ~= "boolean" then
			return false
		end
		if on and playerData.get(player) == nil then
			return false
		end
		autoRoll[player] = if on then true else nil
		sendAutoRoll(player)
		return true
	end

	function feature.autoRollOf(player: Player): boolean
		return autoRoll[player] == true
	end

	-- One roll for everyone rolling; those who cannot roll stop.
	function feature.autoRollTick()
		for player in autoRoll do
			local rolled = false
			guard.run(player, function()
				rolled = feature.roll(player)
			end)
			if not rolled then
				autoRoll[player] = nil
				sendAutoRoll(player)
			end
		end
	end

	function feature.equip(player: Player, id: string): boolean
		local data = playerData.get(player)
		if data == nil or type(id) ~= "string" or not Stats.ownsTitle(data, id) or not rules.has(id) then
			return false
		end
		if Stats.equippedTitleOf(data) == id then
			return true
		end
		return playerData.update(player, function(draft: any)
			Stats.equipTitle(draft, id)
		end, Stats.TITLE_SECTIONS)
	end

	function feature.unequip(player: Player): boolean
		local data = playerData.get(player)
		if data == nil or Stats.equippedTitleOf(data) == nil then
			return false
		end
		return playerData.update(player, function(draft: any)
			Stats.equipTitle(draft, nil)
		end, Stats.TITLE_SECTIONS)
	end

	-- The id of the title shown above the player's head ("" for none).
	function feature.lookOf(data: any): string
		local equipped = Stats.equippedTitleOf(data)
		return if equipped and rules.has(equipped) then equipped else ""
	end

	function feature.publishLooks()
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data then
					dependencies.setTitle(player, feature.lookOf(data))
				end
			end)
		end
	end

	function feature.init()
		local lookWaited = 0
		local rollWaited = 0
		dependencies.onHeartbeat(function(dt: number)
			lookWaited += dt
			if lookWaited >= Titling.LOOK_EVERY then
				lookWaited = 0
				feature.publishLooks()
			end
			rollWaited += dt
			if rollWaited >= Balance.titles.autoRollEvery then
				rollWaited = 0
				feature.autoRollTick()
			end
		end)
		dependencies.onPlayerLeft(function(player: Player)
			autoRoll[player] = nil
		end)
		dependencies.net.on("RollTitle", function(player: Player)
			feature.roll(player)
		end)
		dependencies.net.on("SetAutoRoll", function(player: Player, on: boolean)
			feature.setAutoRoll(player, on)
		end)
		dependencies.net.on("TitleEquip", function(player: Player, id: string)
			feature.equip(player, id)
		end)
		dependencies.net.on("TitleUnequip", function(player: Player)
			feature.unequip(player)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Titling)
