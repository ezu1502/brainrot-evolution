--!strict
-- Read-only copy of the local player's state as last sent by the server.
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

-- Calls listener now and after every change.
function Replica.subscribe(listener: (State) -> ())
	table.insert(listeners, listener)
	task.spawn(listener, state)
end

function Replica.init()
	Net.on("PlayerState", function(payload: any)
		state = table.freeze({
			status = payload.status,
			reason = payload.reason,
			retryAt = if payload.retryIn then os.clock() + payload.retryIn else nil,
			data = payload.data,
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
