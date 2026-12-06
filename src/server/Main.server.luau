--!strict
-- Server entry point. Add each server module here, in start order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.core.Bootstrap)
local Net = require(script.Parent.platform.Net)
local PlayerDataService = require(script.Parent.platform.PlayerData.PlayerDataService)
local Click = require(script.Parent.features.Click)
local Rebirth = require(script.Parent.features.Rebirth)

local modules: { Bootstrap.Entry } = {
	{ name = "Net", module = Net :: any },
	{ name = "PlayerData", module = PlayerDataService :: any },
	{ name = "Click", module = Click.new({ net = Net, playerData = PlayerDataService }) :: any },
	{ name = "Rebirth", module = Rebirth.new({ net = Net, playerData = PlayerDataService }) :: any },
}

Bootstrap.run(modules)
print(`[Server] started ({#modules} modules)`)
