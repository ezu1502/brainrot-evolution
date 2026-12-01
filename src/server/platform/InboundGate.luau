--!strict
--[[
	Decides whether a client message may reach its handler: a token bucket per
	sender, then argument validation. Rejected messages also spend a token.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.net.Contract)

type Bucket = { tokens: number, updatedAt: number }

local InboundGate = {}

function InboundGate.new(definition: Contract.Inbound, clock: () -> number)
	local buckets: { [unknown]: Bucket } = {}
	local gate = {}

	function gate.allow(sender: unknown, ...: unknown): boolean
		local now = clock()
		local bucket = buckets[sender]
		if not bucket then
			bucket = { tokens = definition.burst, updatedAt = now }
			buckets[sender] = bucket
		end

		local refill = (now - bucket.updatedAt) * definition.perSecond
		bucket.tokens = math.min(definition.burst, bucket.tokens + refill)
		bucket.updatedAt = now

		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1

		-- A validator that errors on hostile input counts as a rejection.
		local ok, valid = pcall(definition.validate, ...)
		return ok and valid == true
	end

	function gate.forget(sender: unknown)
		buckets[sender] = nil
	end

	return table.freeze(gate)
end

return table.freeze(InboundGate)
