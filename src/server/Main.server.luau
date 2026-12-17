--!strict
-- Server entry point. Add each server module here, in start order.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bootstrap = require(ReplicatedStorage.Shared.core.Bootstrap)
local Net = require(script.Parent.platform.Net)
local PlayerDataService = require(script.Parent.platform.PlayerData.PlayerDataService)
local Click = require(script.Parent.features.Click)
local Rebirth = require(script.Parent.features.Rebirth)
local AutoClick = require(script.Parent.features.AutoClick)
local Entitlements = require(script.Parent.platform.Entitlements)
local TrainingPads = require(script.Parent.features.TrainingPads)
local Bubbles = require(script.Parent.features.Bubbles)
local WorldPads = require(script.Parent.platform.WorldPads)
local Fighting = require(script.Parent.features.Fighting)
local TestTools = require(script.Parent.features.TestTools)
local Teleporting = require(script.Parent.features.Teleporting)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Upgrading = require(script.Parent.features.Upgrading)
local Walking = require(script.Parent.features.Walking)
local Brainrotting = require(script.Parent.features.Brainrotting)
local Petting = require(script.Parent.features.Petting)
local Titling = require(script.Parent.features.Titling)
local Trailing = require(script.Parent.features.Trailing)
local Boosting = require(script.Parent.features.Boosting)
local Rewarding = require(script.Parent.features.Rewarding)
local Questing = require(script.Parent.features.Questing)
local Settings = require(script.Parent.features.Settings)
local Shopping = require(script.Parent.features.Shopping)
local Friends = require(script.Parent.features.Friends)
local PerPlayer = require(script.Parent.platform.PerPlayer)
local FeedbackFeature = require(script.Parent.features.Feedback)
local FeedbackInbox = require(script.Parent.platform.FeedbackInbox)
local Ranking = require(script.Parent.features.Ranking)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Purchases = require(script.Parent.platform.Purchases)
local Products = require(ReplicatedStorage.Shared.config.Products)
local MarketplaceService = game:GetService("MarketplaceService")
local WorldEggs = require(script.Parent.platform.WorldEggs)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local WorldBrainrots = require(script.Parent.platform.WorldBrainrots)
local Brainrots = require(ReplicatedStorage.Shared.rules.Brainrots)
local WorldStages = require(script.Parent.platform.WorldStages)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)

local function onHeartbeat(callback: (dt: number) -> ())
	RunService.Heartbeat:Connect(callback)
end

local function onPlayerLeft(callback: (player: Player) -> ())
	Players.PlayerRemoving:Connect(function(player: Player)
		callback(player)
	end)
end

-- Playing with friends (Phase 10): each friend of a player in the server
-- adds to their Power; the count is published as the attribute FriendsHere.
local friends = Friends.new({
	players = function()
		return Players:GetPlayers()
	end,
	isFriends = function(a: Player, b: Player): boolean?
		local ok, result = pcall(a.IsFriendsWithAsync, a, b.UserId)
		return if ok and type(result) == "boolean" then result else nil
	end,
	setCount = function(player: Player, count: number)
		if player:GetAttribute("FriendsHere") ~= count then
			player:SetAttribute("FriendsHere", count)
		end
	end,
	onPlayerJoined = function(callback: (player: Player) -> ())
		Players.PlayerAdded:Connect(callback)
		for _, player in Players:GetPlayers() do
			task.spawn(callback, player)
		end
	end,
	onPlayerLeft = onPlayerLeft,
})
friends.init()

local trainingPads = TrainingPads.new({
	net = Net,
	playerData = PlayerDataService,
	pads = function()
		return WorldPads.zones()
	end,
	players = function()
		return Players:GetPlayers()
	end,
	positionOf = WorldPads.positionOf,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	friendsOf = friends.friendsOf,
})
local activePad = trainingPads.activeOf
local random = Random.new()

local autoClick = AutoClick.new({
	net = Net,
	playerData = PlayerDataService,
	entitlements = Entitlements,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	activePad = activePad,
	friendsOf = friends.friendsOf,
})

-- Every player, those already here and those joining.
local function onPlayer(callback: (player: Player) -> ())
	Players.PlayerAdded:Connect(callback)
	for _, player in Players:GetPlayers() do
		task.spawn(callback, player)
	end
end

-- Purchase credits (Phase 9): a product bought and not used yet. Taking one
-- is its own data change; giving one back undoes it.
local function useCredit(player: Player, key: string): boolean
	local data = PlayerDataService.get(player)
	if data == nil or Stats.creditsOf(data, key) <= 0 then
		return false
	end
	local ok, done = pcall(PlayerDataService.update, player, function(draft: any)
		assert(Stats.useCredit(draft, key), "no credit")
	end, Stats.PURCHASE_SECTIONS)
	return ok and done == true
end
local function refundCredit(player: Player, key: string)
	PlayerDataService.update(player, function(draft: any)
		Stats.addCredit(draft, key)
	end, Stats.PURCHASE_SECTIONS)
end
local function offerPurchase(player: Player, key: string)
	Net.send("BuyPrompt", player, { key = key })
end
-- Opens Roblox's purchase window from the server (the paid eggs: checked
-- here first). With no id in this experience (the Dev Test, decision (b)),
-- the client shows that purchases open at launch.
local function promptProduct(player: Player, key: string)
	local ids = (Products.ids :: any)[game.GameId]
	local id = ids and ids.products[key]
	if type(id) == "number" and id > 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	else
		offerPurchase(player, key)
	end
end

-- Paid random items (Phase 9, Roblox's rule): asked once per player from
-- PolicyService; unknown or failed counts as not allowed. The attribute
-- PaidRandomAllowed lets the client hide the paid eggs.
local PolicyService = game:GetService("PolicyService")
local paidRandom: { [Player]: boolean } = {}
onPlayer(function(player: Player)
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	local allowed = ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false
	if player.Parent then
		paidRandom[player] = allowed
		player:SetAttribute("PaidRandomAllowed", allowed)
	end
end)
onPlayerLeft(function(player: Player)
	paidRandom[player] = nil
end)

local fighting = Fighting.new({
	net = Net,
	playerData = PlayerDataService,
	rooms = WorldStages.rooms,
	players = function()
		return Players:GetPlayers()
	end,
	positionOf = WorldPads.positionOf,
	clock = os.clock,
	random = random,
	autoMode = autoClick.modeOf,
	entitlements = Entitlements,
	useCredit = useCredit,
	offerPurchase = offerPurchase,
	hold = function(player: Player, held: boolean)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = held
		end
	end,
	respawn = function(player: Player)
		task.spawn(function()
			player:LoadCharacterAsync()
		end)
	end,
	toSpawn = function(player: Player)
		local character = player.Character
		local points = WorldStages.spawnPoints()
		if character and #points > 0 then
			local point = points[random:NextInteger(1, #points)]
			character:PivotTo(CFrame.new(point + Vector3.new(0, 3, 0)))
		end
	end,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
})

-- Potions (Phase 8): given by the game, counted down while playing. Made
-- before the modules, as the test tools give potions through it.
-- Set once the quests exist (they come after the modules); the test tools
-- count through it.
local countQuest: any = nil
-- Set once the purchases exist; the test tools buy through it.
local testBuy: any = nil

local boosting = Boosting.new({
	net = Net,
	playerData = PlayerDataService,
	players = function()
		return Players:GetPlayers()
	end,
	onHeartbeat = onHeartbeat,
})

local teleporting = Teleporting.new({
	net = Net,
	playerData = PlayerDataService,
	rooms = WorldStages.rooms,
	fighting = fighting,
	moveTo = function(player: Player, position: Vector3)
		local character = player.Character
		if character then
			character:PivotTo(CFrame.new(position))
		end
	end,
	onPlayer = onPlayer,
})

local modules: { Bootstrap.Entry } = {
	{ name = "Net", module = Net :: any },
	{ name = "PlayerData", module = PlayerDataService :: any },
	{ name = "TrainingPads", module = trainingPads :: any },
	{ name = "Click", module = Click.new({ net = Net, playerData = PlayerDataService, activePad = activePad, friendsOf = friends.friendsOf }) :: any },
	{
		name = "Rebirth",
		module = Rebirth.new({
			net = Net,
			playerData = PlayerDataService,
			blocked = fighting.inJourney,
			entitlements = Entitlements,
			onHeartbeat = onHeartbeat,
			onPlayerLeft = onPlayerLeft,
		}) :: any,
	},
	{
		name = "Bubbles",
		module = Bubbles.new({
			net = Net,
			playerData = PlayerDataService,
			activePad = activePad,
			players = function()
				return Players:GetPlayers()
			end,
			clock = os.clock,
			random = function()
				return random:NextNumber()
			end,
			onHeartbeat = onHeartbeat,
			onPlayerLeft = onPlayerLeft,
			friendsOf = friends.friendsOf,
		}) :: any,
	},
	{ name = "AutoClick", module = autoClick :: any },
	{ name = "Fighting", module = fighting :: any },
	{
		name = "TestTools",
		module = TestTools.new({
			playerData = PlayerDataService,
			entitlements = Entitlements,
			onPlayer = onPlayer,
			log = print,
			grantPotion = boosting.grant,
			countQuest = function(player: Player, counter: string, amount: number): boolean
				if countQuest == nil then
					return false
				end
				(countQuest :: any)(player, counter, amount)
				return true
			end,
			testBuy = function(player: Player, key: string): boolean
				return testBuy ~= nil and (testBuy :: any)(player, key)
			end,
			setFriends = friends.setTest,
		}) :: any,
	},
	{ name = "Boosting", module = boosting :: any },
	-- The FEEDBACK totem (Phase 10): messages to the developer, one a day.
	{
		name = "Feedback",
		module = FeedbackFeature.new({
			net = Net,
			playerData = PlayerDataService,
			store = { save = FeedbackInbox.save },
			now = function(): number
				return os.time()
			end,
		}) :: any,
	},
	-- The SHOP's Trophy part (Phase 9): potions bought with Trophies.
	{ name = "Shopping", module = Shopping.new({ net = Net, playerData = PlayerDataService }) :: any },
	{ name = "Upgrading", module = Upgrading.new({ net = Net, playerData = PlayerDataService }) :: any },
	{
		name = "Walking",
		module = Walking.new({
			players = function()
				return Players:GetPlayers()
			end,
			playerData = PlayerDataService,
			setSpeed = function(player: Player, speed: number)
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.WalkSpeed ~= speed then
					humanoid.WalkSpeed = speed
				end
			end,
			onHeartbeat = onHeartbeat,
		}) :: any,
	},
	{ name = "Teleporting", module = teleporting :: any },
}

Bootstrap.run(modules)
-- A pad of the map that does not match the table would silently give nothing.
for _, problem in WorldPads.problems(Pads.default.count) do
	warn(`[Pads] {problem}`)
end
local bossStages: { [number]: boolean } = {}
for _, boss in Balance.stages.bosses do
	bossStages[boss.stage] = true
end
for _, problem in WorldStages.problems(Balance.stages.enemies.max, nil, bossStages) do
	warn(`[Stages] {problem}`)
end

-- The Brainrot podiums: their E buttons go to the server's Brainrotting.
local podiumSpots: { [number]: Vector3 } = {}
for _, podium in WorldBrainrots.podiums() do
	podiumSpots[podium.index] = podium.prompt.Position
end
local brainrotting = Brainrotting.new({
	net = Net,
	playerData = PlayerDataService,
	positionOf = WorldPads.positionOf,
	podiumAt = function(index: number): Vector3?
		return podiumSpots[index]
	end,
	players = function()
		return Players:GetPlayers()
	end,
	setColor = function(player: Player, color: Color3)
		local character = player.Character
		local colors = character and character:FindFirstChildOfClass("BodyColors")
		if colors and colors.TorsoColor3 ~= color then
			colors.HeadColor3 = color
			colors.TorsoColor3 = color
			colors.LeftArmColor3 = color
			colors.RightArmColor3 = color
			colors.LeftLegColor3 = color
			colors.RightLegColor3 = color
		end
	end,
	onHeartbeat = onHeartbeat,
})
brainrotting.init()
WorldBrainrots.attach(function(player: Player, index: number)
	brainrotting.buy(player, index)
end, function(player: Player, index: number)
	brainrotting.equip(player, index)
end)
for _, problem in WorldBrainrots.problems(Brainrots.default.count()) do
	warn(`[Brainrots] {problem}`)
end

-- Pets: the egg stands' E buttons go to the server's Petting.
local eggSpots: { [number]: Vector3 } = {}
for _, stand in WorldEggs.stands() do
	eggSpots[stand.index] = stand.prompt.Position
end
local petRandom = Random.new()
local petting = Petting.new({
	net = Net,
	playerData = PlayerDataService,
	positionOf = WorldPads.positionOf,
	eggAt = function(index: number): Vector3?
		return eggSpots[index]
	end,
	fuserAt = function(): Vector3?
		local part = WorldEggs.fuser()
		return if part then part.Position else nil
	end,
	random = function(): number
		return petRandom:NextNumber()
	end,
	players = function()
		return Players:GetPlayers()
	end,
	nameOf = function(player: Player): string
		return player.DisplayName
	end,
	entitlements = Entitlements,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	setLook = function(player: Player, text: string)
		if player:GetAttribute("PetLook") ~= text then
			player:SetAttribute("PetLook", text)
		end
	end,
	paidEggsAllowed = function(player: Player): boolean
		return paidRandom[player] == true
	end,
	promptProduct = promptProduct,
})
petting.init()
for _, problem in WorldEggs.problems(Pets.default.eggCount()) do
	warn(`[Eggs] {problem}`)
end
if WorldEggs.fuser() == nil then
	warn("[Eggs] the map has no Pet Fuser (tag PetFuser with a Prompt part): fusing is off")
end

-- Titles: rolled from the TITLES panel; the equipped one shows above the head
-- (attribute "Title", drawn by every client).
local titleRandom = Random.new()
local titling = Titling.new({
	net = Net,
	playerData = PlayerDataService,
	random = function(): number
		return titleRandom:NextNumber()
	end,
	players = function()
		return Players:GetPlayers()
	end,
	nameOf = function(player: Player): string
		return player.DisplayName
	end,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	setTitle = function(player: Player, id: string)
		if player:GetAttribute("Title") ~= id then
			player:SetAttribute("Title", id)
		end
	end,
})
titling.init()

-- Trails: bought from the TRAILS panel; the worn one shows behind everyone
-- (attribute "Trail", drawn by every client). The exclusive ones come with
-- their Game Pass (Phase 9).
local trailing = Trailing.new({
	net = Net,
	playerData = PlayerDataService,
	players = function()
		return Players:GetPlayers()
	end,
	onHeartbeat = onHeartbeat,
	setTrail = function(player: Player, id: string)
		if player:GetAttribute("Trail") ~= id then
			player:SetAttribute("Trail", id)
		end
	end,
	ownsPass = Entitlements.has,
})
trailing.init()

-- The daily login and the playtime rewards (Phase 8). Every message from a
-- player's client (but the automatic sync) and walking count as acting; the
-- attribute "Afk" says when the timers run slow.
local rewarding = Rewarding.new({
	net = Net,
	playerData = PlayerDataService,
	players = function()
		return Players:GetPlayers()
	end,
	positionOf = WorldPads.positionOf,
	clock = os.clock,
	now = function(): number
		return os.time()
	end,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	setAfk = function(player: Player, afk: boolean)
		if player:GetAttribute("Afk") ~= afk then
			player:SetAttribute("Afk", afk)
		end
	end,
})
rewarding.init()

-- Quests (Phase 8): counted from what the game tells each player (and their
-- own clicks); claimed from the QUESTS panel.
local questing = Questing.new({
	net = Net,
	playerData = PlayerDataService,
	now = function(): number
		return os.time()
	end,
	onHeartbeat = onHeartbeat,
	-- Before the data closes, so the last counts are written (Phase 10.5).
	onPlayerLeft = PlayerDataService.beforeClose,
})
questing.init()
Net.onOutbound(function(name: string, player: Player, payload: unknown)
	questing.observe(name, player, payload)
end)
countQuest = questing.count

-- The Settings panel (Phase 8): the announcements switch and the codes.
local settings = Settings.new({
	net = Net,
	playerData = PlayerDataService,
	now = function(): number
		return os.time()
	end,
})
settings.init()

-- Robux (Phase 9). Game Passes: asked once per session, and granted at once
-- when bought; the client is told what it has ("Passes"). Developer
-- Products: given and SAVED before Roblox is told (Purchases); each feature
-- adds what its products give (later steps).
local function sendPasses(player: Player)
	-- The check can end after the player left (Phase 10.5).
	if player.Parent then
		Net.send("Passes", player, { owned = Entitlements.owned(player) })
	end
end
Entitlements.onChange(sendPasses)
-- The passes with an effect on the numbers are copied into the data
-- (purchases.passes), so the shared rules and the client's prediction see
-- them. Checked every second: it covers the data loading after the passes,
-- a purchase, and the test experience's TestPaid.
local passesWaited = 0
-- One player's error stays with them (Phase 10.5).
local passesGuard = PerPlayer.new("passes", warn)
onHeartbeat(function(dt: number)
	passesWaited += dt
	if passesWaited < 1 then
		return
	end
	passesWaited = 0
	for _, player in Players:GetPlayers() do
		passesGuard.run(player, function()
			local data = PlayerDataService.get(player)
			if data == nil then
				return
			end
			local owned = {}
			for key in Balance.passes.effects :: { [string]: any } do
				if Entitlements.has(player, key) then
					table.insert(owned, key)
				end
			end
			local probe = { purchases = { passes = data.purchases.passes } }
			if Stats.setPasses(probe, owned) then
				PlayerDataService.update(player, function(draft: any)
					Stats.setPasses(draft, owned)
				end, Stats.PURCHASE_SECTIONS)
			end
		end)
	end
end)
local function watchTestPaid(player: Player)
	player:GetAttributeChangedSignal("TestPaid"):Connect(function()
		sendPasses(player)
	end)
end
Players.PlayerAdded:Connect(function(player: Player)
	watchTestPaid(player)
	Entitlements.load(player)
end)
for _, player in Players:GetPlayers() do
	watchTestPaid(player)
end
for _, player in Players:GetPlayers() do
	task.spawn(Entitlements.load, player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	Entitlements.forget(player)
end)
-- A pass's Robux for the ranking wait at most SPENT_TRIES x SPENT_RETRY_EVERY
-- seconds for the data to be ready.
local SPENT_TRIES = 12
local SPENT_RETRY_EVERY = 5
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	local key = Entitlements.passKey(passId)
	if purchased and key then
		Entitlements.grant(player, key)
		-- The Robux Spent ranking (Phase 10): the pass's price on Roblox (the
		-- table's if Roblox does not answer). Only passes bought in the game.
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, passId, Enum.InfoType.GamePass)
			local price = if ok and type(info) == "table" and type(info.PriceInRobux) == "number"
				then info.PriceInRobux
				else ((Products.passes :: any)[key] :: any).price
			-- Data paused or loading (Phase 10.5): tried again for a while.
			for _ = 1, SPENT_TRIES do
				if player.Parent == nil then
					return
				end
				local added, done = pcall(PlayerDataService.update, player, function(draft: any)
					Stats.addRobuxSpent(draft, price)
				end, Stats.PURCHASE_SECTIONS)
				if added and done then
					return
				end
				task.wait(SPENT_RETRY_EVERY)
			end
			warn(`[Ranking] {price} Robux of {key} not counted for {player.Name}: data not ready`)
		end)
	end
end)
local productIds = (Products.ids :: any)[game.GameId]
local purchases = Purchases.new({
	playerData = PlayerDataService,
	playerOf = function(userId: number): Player?
		return Players:GetPlayerByUserId(userId)
	end,
	productIds = if productIds then productIds.products else {},
	now = function(): number
		return os.time()
	end,
	log = warn,
})
MarketplaceService.ProcessReceipt = purchases.processReceipt

-- What each Robux product gives (Phase 9, step 3). Those that need a moment
-- (dead, not on a run, a lost streak) become a credit used at once when
-- they can, or kept for later: a purchase is never lost.
local function told(key: string): (player: Player) -> ()
	return function(player: Player)
		Net.send("Purchased", player, { key = key })
	end
end
local function skipStage(player: Player): boolean
	return teleporting.skip(player, function(who: Player): boolean
		return useCredit(who, "skipStage")
	end, function(who: Player)
		refundCredit(who, "skipStage")
	end)
end
purchases.handle("skipRebirth", {
	-- A Rebirth in every sense (multiplier, count, pads) without the reset
	-- (spec, section 17).
	sections = { "stats" },
	give = function(_player: Player, draft: any)
		Stats.setRebirths(draft, Stats.rebirthsOf(draft) + 1)
	end,
	after = told("skipRebirth"),
})
for _, entry in {
	{ key = "revive", use = function(player: Player)
		fighting.choose(player, "revive")
	end },
	{ key = "clearStage", use = function(player: Player)
		fighting.choose(player, "clear")
	end },
	{ key = "restoreStreak", use = function(player: Player)
		rewarding.restoreStreak(player)
	end },
	{ key = "skipStage", use = function(player: Player)
		skipStage(player)
	end },
} do
	local key, use = entry.key, entry.use
	purchases.handle(key, {
		sections = {},
		give = function(_player: Player, draft: any)
			Stats.addCredit(draft, key)
		end,
		after = function(player: Player)
			told(key)(player)
			use(player)
		end,
	})
end
-- The paid eggs (Phase 9): each product opens its count of its egg.
for index = 1, Pets.default.eggCount() do
	local egg = Pets.default.eggAt(index) :: string
	for _, product in Pets.default.eggProducts(egg) do
		purchases.handle(product.key, {
			sections = { "pets" },
			give = function(player: Player, draft: any)
				petting.grantEgg(player, draft, egg, product.count)
			end,
			after = function(player: Player)
				told(product.key)(player)
				petting.afterGrant(player)
			end,
		})
	end
end
Net.on("UseCredit", function(player: Player, key: string)
	if key == "skipStage" then
		skipStage(player)
	elseif key == "restoreStreak" then
		rewarding.restoreStreak(player)
	else
		petting.useEggCredit(player, key) -- a paid egg kept for later
	end
end)
testBuy = function(player: Player, key: string): boolean
	if (Products.passes :: any)[key] then
		Entitlements.grant(player, key)
		return true
	end
	if (Products.products :: any)[key] then
		local receipt = `test-{key}-{os.clock()}`
		return purchases.grantKey(player, key, receipt) == Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return false
end

-- Rankings (Phase 10): the scores in OrderedDataStores (one per board), the
-- Tab stats (leaderstats: Power and Rebirths) and the tops sent to everyone.
-- A store that cannot be reached (no API access in Studio, a Roblox outage)
-- is skipped with a warning; the game goes on.
local DataStoreService = game:GetService("DataStoreService")
local orderedStores: { [string]: OrderedDataStore } = {}
-- Writes still running (Phase 10.5: the shutdown waits for them).
local rankWrites = 0
local function orderedStore(name: string): OrderedDataStore
	local store = orderedStores[name]
	if store == nil then
		store = DataStoreService:GetOrderedDataStore(name)
		orderedStores[name] = store
	end
	return store :: OrderedDataStore
end
local names: { [number]: string } = {}
local function nameOf(userId: number): string
	local known = names[userId]
	if known then
		return known
	end
	local here = Players:GetPlayerByUserId(userId)
	if here then
		names[userId] = here.Name
		return here.Name
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	if ok and type(name) == "string" then
		names[userId] = name
		return name
	end
	return "?"
end
local function setStats(player: Player, power: string, rebirths: number)
	local folder = player:FindFirstChild("leaderstats")
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = "leaderstats"
		local powerValue = Instance.new("StringValue")
		powerValue.Name = Labels.ranking.tabPower
		powerValue.Parent = made
		local rebirthsValue = Instance.new("IntValue")
		rebirthsValue.Name = Labels.ranking.tabRebirths
		rebirthsValue.Parent = made
		made.Parent = player
		folder = made
	end
	local powerValue = (folder :: Instance):FindFirstChild(Labels.ranking.tabPower)
	local rebirthsValue = (folder :: Instance):FindFirstChild(Labels.ranking.tabRebirths)
	if powerValue and powerValue:IsA("StringValue") and powerValue.Value ~= power then
		powerValue.Value = power
	end
	if rebirthsValue and rebirthsValue:IsA("IntValue") and rebirthsValue.Value ~= rebirths then
		rebirthsValue.Value = rebirths
	end
end
local ranking = Ranking.new({
	net = Net,
	playerData = PlayerDataService,
	players = function()
		return Players:GetPlayers()
	end,
	stores = {
		write = function(store: string, key: string, score: number)
			rankWrites += 1
			task.spawn(function()
				local ok, problem = pcall(function()
					orderedStore(store):SetAsync(key, score)
				end)
				rankWrites -= 1
				if not ok then
					warn(`[Ranking] {store} not written: {problem}`)
				end
			end)
		end,
		readTop = function(store: string, count: number, done: (entries: { Ranking.Entry }?) -> ())
			task.spawn(function()
				local ok, page = pcall(function()
					return orderedStore(store):GetSortedAsync(false, count):GetCurrentPage()
				end)
				if not ok or type(page) ~= "table" then
					warn(`[Ranking] {store} not read: {page}`)
					done(nil)
					return
				end
				local entries: { Ranking.Entry } = {}
				for _, row in page do
					local userId = tonumber(row.key)
					if userId and type(row.value) == "number" then
						table.insert(entries, { u = userId, n = nameOf(userId), s = row.value })
					end
				end
				done(entries)
			end)
		end,
	},
	now = function(): number
		return os.time()
	end,
	setStats = setStats,
	onHeartbeat = onHeartbeat,
	onPlayerLeft = onPlayerLeft,
	onPlayerJoined = onPlayer,
})
ranking.init()
-- Shutting down (Phase 10.5): the scores of everyone still here are written,
-- and the writes running are waited for (at most RANK_SHUTDOWN_WAIT seconds;
-- Roblox gives a server 30 in all).
local RANK_SHUTDOWN_WAIT = 15
game:BindToClose(function()
	pcall(ranking.tick)
	pcall(ranking.writeChanged)
	local started = os.clock()
	while rankWrites > 0 and os.clock() - started < RANK_SHUTDOWN_WAIT do
		task.wait(0.2)
	end
end)

Net.onInbound(function(player: Player, name: string)
	if name ~= "RequestSync" then
		rewarding.noteAction(player)
	end
	if name == "Click" then
		questing.count(player, "clicks", 1)
	end
end)
print(`[Server] started ({#modules} modules)`)
