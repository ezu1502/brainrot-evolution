--!strict
--[[
	Public API of the player data on the server.

	  get(player)              read-only data, or nil unless it may change
	  update(player, mutator)  the only way to change progress

	This file only connects PlayerDataRuntime, which holds the logic, to the
	real Roblox services. It is the only place that reaches DataStores.

	There is no fallback storage. If the DataStore is unavailable (including
	Studio without API access) players stay blocked.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Net = require(script.Parent.Parent.Net)
local PlayerDataRuntime = require(script.Parent.PlayerDataRuntime)

return PlayerDataRuntime.new({
	players = Players,
	net = Net,
	getDataStore = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	bindToClose = function(callback: () -> ())
		game:BindToClose(callback)
	end,
	newSessionId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	-- The wrappers around os.time and math.random fix their signatures:
	-- both accept optional arguments that must not be part of this contract.
	now = function(): number
		return os.time()
	end,
	clock = os.clock, -- elapsed time, unaffected by clock adjustments
	sleep = function(seconds: number)
		task.wait(seconds)
	end,
	spawn = function(callback: () -> ())
		task.spawn(callback)
	end,
	delay = function(seconds: number, callback: () -> ())
		task.delay(seconds, callback)
	end,
	every = function(seconds: number, callback: () -> ())
		task.spawn(function()
			while true do
				task.wait(seconds)
				callback()
			end
		end)
	end,
	random = function(): number
		return math.random()
	end,
	log = function(message: string)
		warn(`[PlayerData] {message}`)
	end,
})
