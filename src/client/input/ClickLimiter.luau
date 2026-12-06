--!strict
--[[
	Client-side mirror of the server's Click limit (the same token bucket, with
	the same values from the Contract). The server stays the authority: this
	only keeps the client from showing a gain for a click the server would drop.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.net.Contract)

local ClickLimiter = {}

function ClickLimiter.new(clock: () -> number)
	local definition = Contract.toServer.Click
	local tokens = definition.burst
	local updatedAt = clock()

	local limiter = {}

	-- Spends a token if one is available; returns whether the click may go.
	function limiter.allow(): boolean
		local now = clock()
		tokens = math.min(definition.burst, tokens + (now - updatedAt) * definition.perSecond)
		updatedAt = now
		if tokens < 1 then
			return false
		end
		tokens -= 1
		return true
	end

	return table.freeze(limiter)
end

return table.freeze(ClickLimiter)
