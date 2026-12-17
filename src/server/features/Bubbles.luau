--!strict
--[[
	Power bubbles, run by the server: for each player on a Training Pad it
	decides when a bubble appears and with which multiplier (Shared.rules.
	Bubbles), tells the client, and credits a collected one only if it really
	exists, is that player's, has not expired, was not collected before and the
	player is still on a pad. A bubble is worth its multiplier in clicks
	(Stats.addClicks), Rebirth and pad included.

	The client cannot invent bubbles. A script could collect each one the
	moment it appears, which gains no more than a perfect player.

	Stepping off the pads removes the player's bubbles. Nothing is saved.

	Remotes: BubbleSpawned { id, multiplier, lifetime }, BubblesCleared {},
	and CollectBubble(id) from the client.

	Dependencies are injected so tests can drive it:
	  net           { on(name, handler), send(name, player, payload) }
	  playerData    { update(player, mutator) -> boolean }
	  activePad     (player) -> pad number?
	  players       () -> { Player }
	  clock         () -> seconds, never jumps
	  random        () -> [0, 1)
	  onHeartbeat   (callback(dt))
	  onPlayerLeft  (callback(player))
	  friendsOf     (player) -> number   friends here (Phase 10; optional: none)
	  log           (message)  reports a player's failure (optional: warn)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.config.Balance)
local BubbleRules = require(ReplicatedStorage.Shared.rules.Bubbles)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read activePad: (player: Player) -> number?,
	read players: () -> { Player },
	read clock: () -> number,
	read random: () -> number,
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read friendsOf: ((player: Player) -> number)?,
	read log: ((message: string) -> ())?,
}

type Bubble = { multiplier: number, expiresAt: number }
type State = { spawner: BubbleRules.Spawner, bubbles: { [number]: Bubble } }

-- A click on the last moment still travels to the server: accepted this late.
local LATE = 0.75

local Bubbles = {}

function Bubbles.new(dependencies: Dependencies)
	local lifetime = Balance.bubbles.lifetime
	local rules = BubbleRules.new(Balance.bubbles, dependencies.random)
	local clock = dependencies.clock
	local states: { [Player]: State } = {}
	local nextId = 0
	local guard = PerPlayer.new("bubbles", dependencies.log or warn)

	local function stateOf(player: Player): State
		local state = states[player]
		if not state then
			state = { spawner = rules.newSpawner(), bubbles = {} }
			states[player] = state
		end
		return state :: State
	end

	local feature = {}

	local function advance(player: Player, dt: number)
		local state = states[player]
		if dependencies.activePad(player) == nil then
			-- Off the pads: the bubbles go; the waiting time is kept.
			if state and next(state.bubbles) then
				table.clear(state.bubbles)
				dependencies.net.send("BubblesCleared", player, {})
			end
			return
		end
		local current = stateOf(player)
		local now = clock()
		local onScreen = 0
		for id, bubble in current.bubbles do
			if now > bubble.expiresAt + LATE then
				current.bubbles[id] = nil
			elseif now < bubble.expiresAt then
				onScreen += 1
			end
		end
		for _, multiplier in current.spawner.advance(dt, onScreen) do
			nextId += 1
			current.bubbles[nextId] = { multiplier = multiplier, expiresAt = now + lifetime }
			dependencies.net.send("BubbleSpawned", player, { id = nextId, multiplier = multiplier, lifetime = lifetime })
		end
	end

	-- Moves every player's bubbles forward by dt seconds.
	function feature.step(dt: number)
		for _, player in dependencies.players() do
			guard.run(player, function()
				advance(player, dt)
			end)
		end
	end

	-- Credits a bubble if the player may have it; returns whether it counted.
	function feature.collect(player: Player, id: number): boolean
		local state = states[player]
		local bubble = state and state.bubbles[id]
		if not state or not bubble then
			return false
		end
		if clock() > bubble.expiresAt + LATE then
			state.bubbles[id] = nil
			return false
		end
		local pad = dependencies.activePad(player)
		if pad == nil then
			return false
		end
		-- Removed first: a bubble counts once, whatever happens next.
		state.bubbles[id] = nil
		local friendsOf = dependencies.friendsOf
		local friends = if friendsOf then friendsOf(player) else nil
		return dependencies.playerData.update(player, function(draft: any)
			Stats.addClicks(draft, bubble.multiplier, pad, friends)
		end, Stats.SECTIONS)
	end

	function feature.init()
		dependencies.net.on("CollectBubble", function(player: Player, id: number)
			feature.collect(player, id)
		end)
		dependencies.onPlayerLeft(function(player: Player)
			states[player] = nil
		end)
	end

	function feature.start()
		dependencies.onHeartbeat(feature.step)
	end

	return table.freeze(feature)
end

return table.freeze(Bubbles)
