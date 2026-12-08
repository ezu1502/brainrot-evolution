--!strict
-- Every remote of the game. Anything not listed here does not exist.
local Balance = require(script.Parent.Parent.config.Balance)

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

-- The auto-clicker modes a player may ask for.
local AUTO_CLICK_MODES: { [string]: boolean } = { off = true, free = true, op = true }
table.freeze(AUTO_CLICK_MODES)

local function oneAutoClickMode(...: unknown): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local mode = ...
	return type(mode) == "string" and AUTO_CLICK_MODES[mode] == true
end

local toServer: { [string]: Inbound } = {
	-- The client is listening and wants the current state.
	RequestSync = { burst = 3, perSecond = 0.5, validate = noArguments },
	-- The player asks to try loading their data again.
	RetryLoad = { burst = 2, perSecond = 0.2, validate = noArguments },
	-- The player clicked. No arguments: the server decides what a click is
	-- worth. The limit is a balancing value, so it lives in Balance.
	Click = {
		burst = Balance.click.rate.burst,
		perSecond = Balance.click.rate.perSecond,
		validate = noArguments,
	},
	-- The player asks for a Rebirth. No arguments: the server checks the
	-- Level and applies it. Pressed by hand, so a low limit.
	Rebirth = { burst = 2, perSecond = 1, validate = noArguments },
	-- The player turns an auto-clicker on or off: exactly one of "off",
	-- "free" or "op". The server checks that "op" is allowed and answers
	-- with AutoClickState.
	SetAutoClick = { burst = 4, perSecond = 2, validate = oneAutoClickMode },
}

for name, definition in toServer do
	-- A broken limit would block or flood a remote: refuse to start instead.
	assert(
		type(definition.burst) == "number" and definition.burst >= 1,
		`Contract: {name}.burst must be a number >= 1`
	)
	assert(
		type(definition.perSecond) == "number" and definition.perSecond > 0 and definition.perSecond < math.huge,
		`Contract: {name}.perSecond must be a finite number > 0`
	)
	table.freeze(definition)
end

return table.freeze({
	FOLDER = "Net",
	toServer = table.freeze(toServer),
	toClient = table.freeze({
		-- { status, reason?, retryIn?, data? } of the receiving player only.
		"PlayerState",
		-- { mode, opOwned } of the receiving player's auto-clicker.
		"AutoClickState",
		-- { pad = number? } the Training Pad the receiving player is on and
		-- gets the multiplier of (nil: none).
		"PadState",
	}),
})
