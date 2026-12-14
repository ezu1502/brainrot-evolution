--!strict
--[[
	The Settings panel on the server (Phase 8, decided 2026-12-14):

	  setSetting(player, name, on)   one of the Settings switches
	                                 (Stats.SETTINGS: music, sfx, lowDetail,
	                                 announcements), saved; the
	                                 announcements and the client read them
	  redeem(player, text)           a code typed by the player: once per
	                                 player, while it lasts; gives its reward
	                                 and answers CodeResult { status = "ok",
	                                 "invalid" or "used", trophies?, potions? }

	The codes are in server/config/Codes, never sent to the clients. A code
	is matched without caring about case or spaces around it.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  now         () -> number            unix seconds (UTC)
	  codes       the list (optional: server/config/Codes)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Codes = require(script.Parent.Parent.config.Codes)

export type Code = { code: string, reward: Rewards.Reward, ends: number? }

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read now: () -> number,
	read codes: { Code }?,
}

local Settings = {}

-- What the player typed, as codes are kept: capitals, no spaces around.
function Settings.normalize(text: string): string
	return string.upper((string.gsub(text, "^%s*(.-)%s*$", "%1")))
end

-- Returns nil if the codes are valid, otherwise the reason.
function Settings.validate(codes: any): string?
	if type(codes) ~= "table" then
		return "codes must be a list"
	end
	local seen: { [string]: boolean } = {}
	for index, row in codes do
		if type(row) ~= "table" or type(row.code) ~= "string" or row.code == "" or Settings.normalize(row.code) ~= row.code then
			return `code {index}: must be capitals with no spaces around`
		end
		if #row.code > 32 then
			return `code {row.code}: at most 32 characters`
		end
		if seen[row.code] then
			return `code {row.code} is listed twice`
		end
		seen[row.code] = true
		local problem = Rewards.validateReward(row.reward)
		if problem then
			return `code {row.code}: {problem}`
		end
		if row.ends ~= nil and type(row.ends) ~= "number" then
			return `code {row.code}: ends must be a unix time`
		end
	end
	return nil
end

function Settings.new(dependencies: Dependencies)
	local codes = dependencies.codes or (Codes :: any)
	local problem = Settings.validate(codes)
	assert(problem == nil, `Settings: {problem}`)
	local byCode: { [string]: Code } = {}
	for _, row in codes do
		byCode[row.code] = row
	end
	local playerData = dependencies.playerData

	local feature = {}

	local known: { [string]: boolean } = {}
	for _, entry in Stats.SETTINGS do
		known[entry.name] = true
	end

	function feature.setSetting(player: Player, name: string, on: boolean): boolean
		local data = playerData.get(player)
		if data == nil or type(name) ~= "string" or not known[name] or type(on) ~= "boolean" then
			return false
		end
		if Stats.settingOf(data, name) == on then
			return true
		end
		return playerData.update(player, function(draft: any)
			draft.settings[name] = on
		end, Stats.SETTINGS_SECTIONS)
	end

	function feature.redeem(player: Player, text: string): string
		local data = playerData.get(player)
		if data == nil or type(text) ~= "string" then
			return "invalid"
		end
		local key = Settings.normalize(text)
		local row = byCode[key]
		local status = "ok"
		if row == nil or (row.ends ~= nil and dependencies.now() > row.ends) then
			status = "invalid"
		elseif data.codes.redeemed[key] then
			status = "used"
		end
		local trophies = BigNum.ZERO
		local potions: { { kind: string, seconds: number, left: number } } = {}
		if status == "ok" then
			local code = row :: Code
			local done = playerData.update(player, function(draft: any)
				table.clear(potions)
				assert(not draft.codes.redeemed[key], "used")
				draft.codes.redeemed[key] = true
				trophies = Stats.giveReward(draft, code.reward)
				for _, potion in code.reward.potions or {} do
					table.insert(potions, { kind = potion.kind, seconds = potion.seconds, left = Stats.potionSecondsOf(draft, potion.kind) })
				end
			end, Stats.CODE_GIVE_SECTIONS)
			if not done then
				status = "invalid"
			end
		end
		if status == "ok" then
			local code = row :: Code
			dependencies.net.send("CodeResult", player, { status = status, trophies = trophies, potions = code.reward.potions or {} })
			for _, potion in potions do
				dependencies.net.send("PotionGranted", player, potion)
			end
		else
			dependencies.net.send("CodeResult", player, { status = status })
		end
		return status
	end

	function feature.init()
		dependencies.net.on("SetSetting", function(player: Player, name: string, on: boolean)
			feature.setSetting(player, name, on)
		end)
		dependencies.net.on("RedeemCode", function(player: Player, text: string)
			feature.redeem(player, text)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Settings)
