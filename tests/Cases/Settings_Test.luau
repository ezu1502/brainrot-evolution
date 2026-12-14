-- Tests for the Settings panel (Phase 8, step 7): the server
-- (Server.features.Settings: the announcements switch and the codes) and the
-- panel built off screen.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Settings = require(server.features.Settings)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Labels = require(shared.content.Labels)
	local Rewards = require(shared.rules.Rewards)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local PLAYER = { Name = "Tester" }
	local CODES = {
		{ code = "HELLO", reward = { trophies = 2, potions = { { kind = "luck", seconds = 60 } } } },
		{ code = "OLD", reward = { trophies = 1 }, ends = 1000 },
	}

	local function setup()
		local env = { data = Schema.default(1), sent = {}, sections = {}, handlers = {}, now = 5000 }
		local function copy(value)
			if type(value) ~= "table" then
				return value
			end
			local result = {}
			for k, v in value do
				result[k] = copy(v)
			end
			return result
		end
		env.feature = Settings.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return env.data
				end,
				update = function(_player, mutator, sections)
					table.insert(env.sections, table.concat(sections or {}, ","))
					local draft = copy(env.data)
					local ok = pcall(mutator, draft)
					if not ok then
						return false
					end
					env.data = draft
					return true
				end,
			},
			now = function()
				return env.now
			end,
			codes = CODES :: any,
		})
		env.feature.init()
		return env
	end

	t.test("the real codes are valid and stay on the server", function()
		local Codes = require(server.config.Codes)
		expect.equal(Settings.validate(Codes), nil)
		expect.equal(shared:FindFirstChild("Codes", true), nil)
		expect.truthy(Settings.validate({ { code = "lower", reward = { trophies = 1 } } }) ~= nil)
		expect.truthy(Settings.validate({ { code = "A", reward = {} } }) ~= nil)
		expect.truthy(Settings.validate({ { code = "A", reward = { trophies = 1 } }, { code = "A", reward = { trophies = 1 } } }) ~= nil)
		expect.equal(Settings.normalize("  hello "), "HELLO")
	end)

	t.test("each switch is saved; the announcements read theirs; unknown names are refused", function()
		local env = setup()
		expect.truthy(env.feature.setSetting(PLAYER :: any, "announcements", false))
		expect.falsy(Stats.announcementsOn(env.data))
		expect.equal(env.sections[1], "settings")
		for _, entry in Stats.SETTINGS do
			expect.truthy(env.feature.setSetting(PLAYER :: any, entry.name, not entry.default))
			expect.equal(Stats.settingOf(env.data, entry.name), not entry.default)
		end
		expect.falsy(env.feature.setSetting(PLAYER :: any, "jetpack", true))
		expect.falsy(env.feature.setSetting(PLAYER :: any, "music", "yes" :: any))
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("defaults: music, SFX and the announcements on; Low Detail off", function()
		local data = Schema.default(1)
		expect.truthy(Stats.settingOf(data, "music"))
		expect.truthy(Stats.settingOf(data, "sfx"))
		expect.falsy(Stats.settingOf(data, "lowDetail"))
		expect.truthy(Stats.announcementsOn(data))
		local v15 = Schema.default(1)
		v15.settings = { announcements = false }
		local migrated = Schema.migrations[15](v15)
		expect.equal(Schema.validate(migrated), nil)
		expect.falsy(migrated.settings.announcements) -- kept
		expect.truthy(migrated.settings.music)
	end)

	t.test("the SFX switch mutes every effect at once", function()
		local Sfx = require(client.ui.Sfx)
		Sfx.setOn(false)
		expect.equal(Sfx.group().Volume, 0)
		Sfx.setOn(true)
		expect.equal(Sfx.group().Volume, 1)
		Sfx.group():Destroy()
	end)

	t.test("a code works once per player, whatever the case and spaces", function()
		local env = setup()
		expect.equal(env.feature.redeem(PLAYER :: any, "  hello "), "ok")
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), Rewards.default.trophiesOf(CODES[1].reward, 0)))
		expect.equal(Stats.potionSecondsOf(env.data, "luck"), 60)
		expect.equal(env.sections[1], "codes,stats,potions")
		expect.equal(env.sent[1].name, "CodeResult")
		expect.equal(env.sent[1].payload.status, "ok")
		expect.equal(env.sent[2].name, "PotionGranted")
		expect.equal(env.feature.redeem(PLAYER :: any, "HELLO"), "used")
		expect.equal(env.feature.redeem(PLAYER :: any, "NOPE"), "invalid")
		expect.equal(env.feature.redeem(PLAYER :: any, "old"), "invalid") -- ended
		expect.equal(#env.sections, 1) -- only the good one changed the data
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("the remotes go to the feature", function()
		local env = setup()
		env.handlers.SetSetting(PLAYER, "announcements", false)
		expect.falsy(Stats.announcementsOn(env.data))
		env.handlers.RedeemCode(PLAYER, "hello")
		expect.truthy(env.data.codes.redeemed.HELLO)
	end)

	t.test("version 14 data migrates to version 15: no codes used yet", function()
		local v14 = Schema.default(1)
		v14.codes = nil
		local data = Schema.migrations[14](v14)
		expect.equal(Schema.validate(data), nil)
		expect.equal(next(data.codes.redeemed), nil)
		expect.throws(function()
			Schema.migrations[14](Schema.default(1))
		end)
		local wrong = Schema.default(1)
		wrong.codes.redeemed.X = 1
		expect.equal(Schema.validate(wrong), "codes is invalid")
	end)

	t.test("the panel shows the switch and the code's answer", function()
		local SettingsPanel = require(client.ui.SettingsPanel)
		local window = SettingsPanel.build()
		SettingsPanel.render({ music = true, sfx = false, lowDetail = false, announcements = true })
		local on, off = Labels.settings.on, Labels.settings.off
		expect.equal(SettingsPanel.texts().switches, `music={on},sfx={off},lowDetail={off},announcements={on}`)
		SettingsPanel.showResult("used")
		expect.equal(SettingsPanel.texts().result, Labels.settings.results.used)
		local typed = {}
		SettingsPanel.on("redeem", function(text)
			table.insert(typed, text)
		end)
		SettingsPanel.press("redeem", "HELLO")
		expect.equal(typed[1], "HELLO")
		window:Destroy()
	end)
end
