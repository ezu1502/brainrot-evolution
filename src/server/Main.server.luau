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

local modules: { Bootstrap.Entry } = {
	{ name = "Net", module = Net :: any },
	{ name = "PlayerData", module = PlayerDataService :: any },
	{ name = "Click", module = Click.new({ net = Net, playerData = PlayerDataService }) :: any },
	{ name = "Rebirth", module = Rebirth.new({ net = Net, playerData = PlayerDataService }) :: any },
	{
		name = "AutoClick",
		module = AutoClick.new({
			net = Net,
			playerData = PlayerDataService,
			entitlements = Entitlements,
			onHeartbeat = function(callback)
				RunService.Heartbeat:Connect(callback)
			end,
			onPlayerLeft = function(callback)
				Players.PlayerRemoving:Connect(function(player: Player)
					callback(player)
				end)
			end,
		}) :: any,
	},
}

Bootstrap.run(modules)
print(`[Server] started ({#modules} modules)`)
