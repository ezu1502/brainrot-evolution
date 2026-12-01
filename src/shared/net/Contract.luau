--!strict
-- Every remote of the game. Anything not listed here does not exist.

export type Inbound = {
	-- Per player: bursts of `burst`, refilling `perSecond`.
	burst: number,
	perSecond: number,
	-- Receives the arguments exactly as the client sent them.
	validate: (...unknown) -> boolean,
}

local function noArguments(...: unknown): boolean
	return select("#", ...) == 0
end

local toServer: { [string]: Inbound } = {
	-- The client is listening and wants the current state.
	RequestSync = { burst = 3, perSecond = 0.5, validate = noArguments },
	-- The player asks to try loading their data again.
	RetryLoad = { burst = 2, perSecond = 0.2, validate = noArguments },
}

for _, definition in toServer do
	table.freeze(definition)
end

return table.freeze({
	FOLDER = "Net",
	toServer = table.freeze(toServer),
	toClient = table.freeze({
		-- { status, reason?, retryIn?, data? } of the receiving player only.
		"PlayerState",
	}),
})
