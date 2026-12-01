--!strict
-- Client side of the remotes declared in Shared.net.Contract.
-- Main waits for the folder before requiring this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.net.Contract)

local Net = {}

local function remote(name: string): RemoteEvent
	local folder = ReplicatedStorage:FindFirstChild(Contract.FOLDER) :: Instance
	local found = folder:FindFirstChild(name)
	assert(found, `Net: unknown remote {name}`)
	return found :: RemoteEvent
end

function Net.on(name: string, handler: (...any) -> ())
	remote(name).OnClientEvent:Connect(handler)
end

function Net.send(name: string, ...: unknown)
	remote(name):FireServer(...)
end

return table.freeze(Net)
