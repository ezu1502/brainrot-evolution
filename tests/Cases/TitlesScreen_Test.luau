-- Tests for the title screens (Phase 7, step 5b): what they show (client
-- state/TitlesView), the panel built off screen, the banner, the
-- announcement and the tags over heads.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Labels = require(shared.content.Labels)
	local Titles = require(shared.rules.Titles)
	local Draw = require(shared.rules.Draw)
	local Stats = require(shared.rules.Stats)
	local TitlesView = require(client.state.TitlesView)
	local expect = t.expect

	local rules = Titles.default
	local list = rules.list()
	local secret, weak, strong
	for _, id in list do
		local rarity = rules.title(id).rarity
		if rarity == "secret" then
			secret = id
		elseif rarity == "common" and weak == nil then
			weak = id
		elseif rarity == "legendary" then
			strong = id
		end
	end

	t.test("every title has a shown name", function()
		for _, id in list do
			expect.truthy((Labels.titles.names :: any)[id] ~= nil)
		end
	end)

	t.test("mine: the titles owned, the strongest first; collection without the Secret", function()
		local data = Schema.default(1)
		Stats.addTitle(data, weak)
		Stats.addTitle(data, strong)
		Stats.equipTitle(data, weak)
		local screen = TitlesView.screen(data, "ready")
		expect.equal(#screen.mine, 2)
		expect.equal(screen.mine[1].id, strong)
		expect.equal(screen.mine[2].equipped, true)
		expect.equal((screen.equipped :: any).id, weak)
		expect.equal(screen.owned, 2)
		expect.equal(screen.total, #list - 1) -- the Secret is a secret
		for _, chip in screen.chips do
			expect.truthy(chip.rarity ~= "secret")
		end
		expect.equal(#screen.chips, #Draw.rarities() - 1)
	end)

	t.test("catalog: every title, the ones not had censored, the Secret only once owned", function()
		local data = Schema.default(1)
		Stats.addTitle(data, weak)
		local screen = TitlesView.screen(data, "ready")
		expect.equal(#screen.catalog, #list - 1)
		local seenWeak = false
		for _, tile in screen.catalog do
			expect.truthy(tile.id ~= secret)
			if tile.id == weak then
				seenWeak = true
				expect.equal(tile.name, TitlesView.nameOf(weak))
			else
				expect.equal(tile.name, nil)
			end
			expect.truthy(type(tile.chance) == "number" and (tile.chance :: number) > 0)
		end
		expect.truthy(seenWeak)
		Stats.addTitle(data, secret)
		screen = TitlesView.screen(data, "ready")
		expect.equal(#screen.catalog, #list)
		expect.equal(screen.total, #list)
		for _, tile in screen.catalog do
			if tile.id == secret then
				expect.equal(tile.chance, nil) -- never its chance
				expect.equal(tile.name, TitlesView.nameOf(secret))
			end
		end
	end)

	t.test("a roll can be paid only with the Trophies and the data ready", function()
		local data = Schema.default(1)
		expect.falsy(TitlesView.screen(data, "ready").canRoll)
		Stats.setTrophies(data, rules.rollPrice())
		expect.truthy(TitlesView.canRoll(data, "ready"))
		expect.falsy(TitlesView.canRoll(data, "paused"))
	end)

	t.test("the panel draws both tabs and reports presses", function()
		local TitlesPanel = require(client.ui.TitlesPanel)
		local window = TitlesPanel.build()
		local data = Schema.default(1)
		Stats.setTrophies(data, BigNum.new(1, 6))
		TitlesPanel.render(TitlesView.screen(data, "ready"))
		local texts = TitlesPanel.texts()
		expect.equal(texts.equipped, Labels.titles.none)
		expect.equal(texts.tiles, "") -- none owned yet
		expect.equal(texts.chips, tostring(#Draw.rarities() - 1))
		expect.equal(texts.collection, string.format(Labels.titles.collection, 0, #list - 1))
		Stats.addTitle(data, strong)
		Stats.equipTitle(data, strong)
		TitlesPanel.render(TitlesView.screen(data, "ready"))
		texts = TitlesPanel.texts()
		expect.equal(texts.tiles, TitlesView.nameOf(strong))
		expect.truthy(string.find(texts.equipped, TitlesView.nameOf(strong), 1, true) ~= nil)
		TitlesPanel.showTab("catalog")
		texts = TitlesPanel.texts()
		expect.equal(texts.tab, "catalog")
		local _, count = string.gsub(texts.tiles, "%?%?%?", "")
		expect.equal(count, #list - 2) -- all but the Secret and the one owned
		TitlesPanel.setAutoRoll(true)
		expect.equal(TitlesPanel.texts().auto, Labels.titles.on)
		TitlesPanel.showRoll("Noob", "common", false)
		expect.equal(TitlesPanel.texts().last, string.format(Labels.titles.rolledOld, "Noob"))
		local pressed = {}
		TitlesPanel.on("equip", function(id)
			table.insert(pressed, id)
		end)
		TitlesPanel.press("equip", strong)
		expect.equal(pressed[1], strong)
		window:Destroy()
	end)

	t.test("a new title's banner and a title's announcement", function()
		local Banner = require(client.ui.Banner)
		local gui = Banner.build()
		Banner.titleUnlocked("Speedy", 1.6)
		local title, subtitle = Banner.texts()
		expect.equal(title, string.format(Labels.titles.unlocked, "Speedy"))
		expect.equal(subtitle, string.format(Labels.titles.power, "1.6"))
		gui:Destroy()
		local PetMoments = require(client.ui.PetMoments)
		local reveal, band = PetMoments.build()
		PetMoments.announce("Ezu", "mythic", "Title 29", "title")
		expect.equal(PetMoments.texts().announce, "Ezu got a MYTHIC title: Title 29!")
		PetMoments.announce("Ezu", "secret", nil, "title")
		expect.equal(PetMoments.texts().announce, "Ezu got a SECRET title: ?????!")
		reveal:Destroy()
		band:Destroy()
	end)

	t.test("the tag over the head reads the published title", function()
		local TitleTags = require(client.world.TitleTags)
		local look = TitleTags.look(strong) :: any
		expect.equal(look.text, TitlesView.nameOf(strong))
		expect.equal(look.big, true)
		expect.equal((TitleTags.look(weak) :: any).big, false)
		expect.equal((TitleTags.look(secret) :: any).secret, true)
		expect.equal(TitleTags.look(""), nil)
		expect.equal(TitleTags.look(nil), nil)
		expect.equal(TitleTags.look("gone"), nil)
		expect.truthy(Balance.titles.list[1] ~= nil)
	end)
end
