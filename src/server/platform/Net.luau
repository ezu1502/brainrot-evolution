--!strict
-- Server side of the remotes declared in Shared.net.Contract.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.net.Contract)
local InboundGate = require(script.Parent.InboundGate)

local Net = {}

local remotes: { [string]: RemoteEvent } = {}
local gates: { [string]: any } = {}
local bound: { [string]: boolean } = {}
local inboundListeners: { (player: Player, name: string) -> () } = {}
local outboundListeners: { (name: string, player: Player, payload: unknown) -> () } = {}

function Net.init()
	local folder = Instance.new("Folder")
	folder.Name = Contract.FOLDER

	local function create(name: string)
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end

	for name, definition in Contract.toServer do
		create(name)
		gates[name] = InboundGate.new(definition, os.clock)
	end
	for _, name in Contract.toClient do
		create(name)
	end

	-- Parented last so clients never see a partially filled folder.
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		for _, gate in gates do
			gate.forget(player)
		end
	end)
end

-- One handler per remote. Call during another module's init, after Net.init.
function Net.on(name: string, handler: (player: Player, ...any) -> ())
	local gate = gates[name]
	assert(gate, `Net.on: {name} is not an inbound remote`)
	assert(not bound[name], `Net.on: {name} already has a handler`)
	bound[name] = true

	remotes[name].OnServerEvent:Connect(function(player: Player, ...: any)
		if gate.allow(player, ...) then
			for _, listener in inboundListeners do
				listener(player, name)
			end
			handler(player, ...)
		end
	end)
end

-- Called with every inbound message a gate lets through, before its handler
-- (Phase 8: a player's own actions, for AFK).
function Net.onInbound(listener: (player: Player, name: string) -> ())
	table.insert(inboundListeners, listener)
end

-- Called with every message the server sends (Phase 8: the quests count
-- what happened by what the game tells the player).
function Net.onOutbound(listener: (name: string, player: Player, payload: unknown) -> ())
	table.insert(outboundListeners, listener)
end

function Net.send(name: string, player: Player, payload: unknown)
	assert(table.find(Contract.toClient, name), `Net.send: {name} is not an outbound remote`)
	for _, listener in outboundListeners do
		listener(name, player, payload)
	end
	remotes[name]:FireClient(player, payload)
end

return table.freeze(Net)
