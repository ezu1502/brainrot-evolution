--!strict
-- Read-only copy of the local player's state as last sent by the server.
-- The server sends the whole data at first and on every sync, then only the
-- sections that changed (Shared.net.StateDelta). A message that does not
-- follow the previous one is not applied: the whole state is asked again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StateDelta = require(ReplicatedStorage.Shared.net.StateDelta)
local Net = require(script.Parent.Net)

export type State = {
	status: "loading" | "ready" | "paused" | "failed",
	reason: string?,
	retryAt: number?, -- local os.clock() from which a retry is accepted
	data: any,
}

local Replica = {}

local state: State = { status = "loading", reason = nil, retryAt = nil, data = nil }
local listeners: { (State) -> () } = {}
local seq: number? = nil
local syncAsked = false -- a whole state was asked and has not come yet

-- Calls listener now and after every change.
function Replica.subscribe(listener: (State) -> ())
	table.insert(listeners, listener)
	task.spawn(listener, state)
end

function Replica.init()
	Net.on("PlayerState", function(payload: any)
		local ok, data, newSeq = StateDelta.decode(seq, state.data, payload)
		if not ok then
			seq = nil -- only a whole state is accepted from now on
			if not syncAsked then
				syncAsked = true
				Net.send("RequestSync")
			end
			return
		end
		if payload.full then
			syncAsked = false
		end
		seq = newSeq
		state = table.freeze({
			status = payload.status,
			reason = payload.reason,
			retryAt = if payload.retryIn then os.clock() + payload.retryIn else nil,
			data = data,
		})
		for _, listener in listeners do
			task.spawn(listener, state)
		end
	end)
end

function Replica.start()
	Net.send("RequestSync")
end

return table.freeze(Replica)
