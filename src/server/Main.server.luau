--!strict
-- Server entry point. Add each server module here, in start order.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bootstrap = require(ReplicatedStorage.Shared.core.Bootstrap)
local Net = require(script.Parent.platform.Net)
local PlayerDataService = require(script.Parent.platform.PlayerData.PlayerDataService)
local Click = require(script.Parent.features.Click)
local Rebirth = require(script.Parent.features.Rebirth)
local AutoClick = require(script.Parent.features.AutoClick)
local Entitlements = require(script.Parent.platform.Entitlements)
local TrainingPads = require(script.Parent.features.TrainingPads)
local Bubbles = require(script.Parent.features.Bubbles)
local WorldPads = require(script.Parent.platform.WorldPads)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)

local function onHeartbeat(callback: (dt: number) -> ())
	RunService.Heartbeat:Connect(callback)
end

local function onPlayerLeft(callback: (player: Player) -> ())
	Players.PlayerRemoving:Connect(function(player: Player)
		callback(player)
	end)
end

local trainingPads = TrainingPads.new({
	net = Net,
	playerData = PlayerDataService,
	pads = function()
		return WorldPads.zones()
	end,
	players = function()
		return Players:GetPlayers()
	end,
	positionOf = WorldPads.positionOf,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
})
local activePad = trainingPads.activeOf
local random = Random.new()

local modules: { Bootstrap.Entry } = {
	{ name = "Net", module = Net :: any },
	{ name = "PlayerData", module = PlayerDataService :: any },
	{ name = "TrainingPads", module = trainingPads :: any },
	{ name = "Click", module = Click.new({ net = Net, playerData = PlayerDataService, activePad = activePad }) :: any },
	{ name = "Rebirth", module = Rebirth.new({ net = Net, playerData = PlayerDataService }) :: any },
	{
		name = "Bubbles",
		module = Bubbles.new({
			net = Net,
			playerData = PlayerDataService,
			activePad = activePad,
			players = function()
				return Players:GetPlayers()
			end,
			clock = os.clock,
			random = function()
				return random:NextNumber()
			end,
			onHeartbeat = onHeartbeat,
			onPlayerLeft = onPlayerLeft,
		}) :: any,
	},
	{
		name = "AutoClick",
		module = AutoClick.new({
			net = Net,
			playerData = PlayerDataService,
			entitlements = Entitlements,
			onHeartbeat = onHeartbeat,
			onPlayerLeft = onPlayerLeft,
			activePad = activePad,
		}) :: any,
	},
}

Bootstrap.run(modules)
-- A pad of the map that does not match the table would silently give nothing.
for _, problem in WorldPads.problems(Pads.default.count) do
	warn(`[Pads] {problem}`)
end
print(`[Server] started ({#modules} modules)`)
