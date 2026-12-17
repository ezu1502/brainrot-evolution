--!strict
--[[
	The rankings on the server (Phase 10, decided 2026-12-17). The server is
	the only one who writes a score; the client only shows.

	  * Every second: each player's scores are read from the data (shared
	    rules Rankings) and their Tab stats are set (setStats: Power and
	    Rebirths, the Roblox player list).
	  * Every writeEvery seconds, and when the player leaves: the scores that
	    changed since the last write go to the boards' stores (a score of 0
	    is never written, so the boards hold only players who have one).
	  * Every readEvery seconds (and at start): each board's top is read and
	    sent to every player (Rankings { boards = { { id, entries = { {
	    u = userId, n = name, s = score } } } } }); a player who joins gets
	    the last ones at once.

	  tick() / writeChanged() / readBoards() / joined(player) / left(player)

	Dependencies are injected so tests can run it without Roblox services:
	  net         { send(name, player, payload) }
	  playerData  { get(player) -> data? }
	  players     () -> { Player }
	  stores      { write(store, key, score) (may yield; errors handled
	              there), readTop(store, count, done(entries?)) }
	  now         () -> number   unix seconds (the period of a weekly board)
	  setStats    (player, power: string, rebirths: number) -> ()
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))
	  onPlayerJoined (callback(player))
	  rules       Rankings rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Rankings = require(ReplicatedStorage.Shared.rules.Rankings)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Entry = { u: number, n: string, s: number }

export type Dependencies = {
	read net: {
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
	},
	read players: () -> { Player },
	read stores: {
		read write: (store: string, key: string, score: number) -> (),
		read readTop: (store: string, count: number, done: (entries: { Entry }?) -> ()) -> (),
	},
	read now: () -> number,
	read setStats: (player: Player, power: string, rebirths: number) -> (),
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read onPlayerJoined: (callback: (player: Player) -> ()) -> (),
	read rules: Rankings.Rules?,
}

local Ranking = {}

function Ranking.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("rankings", warn)
	local rules = dependencies.rules or Rankings.default
	local playerData = dependencies.playerData

	-- By player, by board: the newest score seen and the last one written.
	local latest: { [Player]: { [string]: number } } = {}
	local written: { [Player]: { [string]: number } } = {}
	-- The last top read of each board.
	local tops: { [string]: { Entry } } = {}

	local feature = {}

	-- Reads every player's scores and sets their Tab stats.
	function feature.tick()
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data then
					local scores = {}
					for _, board in rules.boards() do
						scores[board.id] = rules.scoreOf(board.id, data)
					end
					latest[player] = scores
					dependencies.setStats(player, NumberFormat.short(Stats.powerOf(data)), Stats.rebirthsOf(data))
				end
			end)
		end
	end

	local function writePlayer(player: Player)
		local scores = latest[player]
		if scores == nil then
			return
		end
		local done = written[player] or {}
		written[player] = done
		local now = dependencies.now()
		for _, board in rules.boards() do
			local score = scores[board.id]
			if score and score > 0 and score ~= done[board.id] then
				done[board.id] = score
				dependencies.stores.write(rules.storeName(board.id, now), tostring(player.UserId), score)
			end
		end
	end

	function feature.writeChanged()
		for _, player in dependencies.players() do
			guard.run(player, function()
				writePlayer(player)
			end)
		end
	end

	local function payload(): any
		local boards = {}
		for _, board in rules.boards() do
			table.insert(boards, { id = board.id, entries = tops[board.id] or {} })
		end
		return { boards = boards }
	end

	local function broadcast()
		local message = payload()
		for _, player in dependencies.players() do
			dependencies.net.send("Rankings", player, message)
		end
	end

	function feature.readBoards()
		local now = dependencies.now()
		for _, board in rules.boards() do
			local id = board.id
			dependencies.stores.readTop(rules.storeName(id, now), rules.top(), function(entries: { Entry }?)
				if entries then
					tops[id] = entries
					broadcast()
				end
			end)
		end
	end

	-- The last tops read (tests and the joining players).
	function feature.tops(): { [string]: { Entry } }
		return tops
	end

	function feature.joined(player: Player)
		dependencies.net.send("Rankings", player, payload())
	end

	function feature.left(player: Player)
		writePlayer(player)
		latest[player] = nil
		written[player] = nil
	end

	function feature.init()
		local ticked, toWrite, toRead = 0, 0, rules.readEvery() -- the first read at once
		dependencies.onHeartbeat(function(dt: number)
			ticked += dt
			toWrite += dt
			toRead += dt
			if ticked >= 1 then
				ticked = 0
				feature.tick()
			end
			if toWrite >= rules.writeEvery() then
				toWrite = 0
				feature.writeChanged()
			end
			if toRead >= rules.readEvery() then
				toRead = 0
				feature.readBoards()
			end
		end)
		dependencies.onPlayerJoined(feature.joined)
		dependencies.onPlayerLeft(feature.left)
	end

	return table.freeze(feature)
end

return table.freeze(Ranking)
