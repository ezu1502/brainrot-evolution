--!strict
-- Client entry point. Add each client module here, in start order.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- init() may not yield, so everything that has to arrive is awaited here.
local shared = ReplicatedStorage:WaitForChild("Shared")
local Bootstrap = require(shared:WaitForChild("core"):WaitForChild("Bootstrap")) :: any
shared:WaitForChild("net"):WaitForChild("Contract")
ReplicatedStorage:WaitForChild("Net")
Players.LocalPlayer:WaitForChild("PlayerGui")

local root = script.Parent :: any
local platform = root:WaitForChild("platform")

local modules = {
	-- DataGate subscribes in init, before Replica.start requests the state.
	{ name = "Replica", module = require(platform:WaitForChild("Replica")) :: any },
	{ name = "DataGate", module = require(root:WaitForChild("ui"):WaitForChild("DataGate")) :: any },
	-- Robux purchases (Phase 9): what the player has, prices, Roblox's window.
	{ name = "Store", module = require(platform:WaitForChild("Store")) :: any },
	-- The HUD first: PowerHud mounts into it, and StatsHud renders into
	-- PowerHud as soon as it subscribes.
	{ name = "Hud", module = require(root:WaitForChild("ui"):WaitForChild("Hud")) :: any },
	{ name = "PowerHud", module = require(root:WaitForChild("ui"):WaitForChild("PowerHud")) :: any },
	{ name = "ClickFeedback", module = require(root:WaitForChild("ui"):WaitForChild("ClickFeedback")) :: any },
	-- Panels: the layer first, then the panels that open on it.
	{ name = "PanelHost", module = require(root:WaitForChild("ui"):WaitForChild("PanelHost")) :: any },
	{ name = "RebirthPanel", module = require(root:WaitForChild("ui"):WaitForChild("RebirthPanel")) :: any },
	-- The player's numbers, published to whatever shows them.
	{ name = "PlayerStats", module = require(root:WaitForChild("state"):WaitForChild("PlayerStats")) :: any },
	{ name = "Clicking", module = require(root:WaitForChild("features"):WaitForChild("Clicking")) :: any },
	{ name = "Rebirthing", module = require(root:WaitForChild("features"):WaitForChild("Rebirthing")) :: any },
	{ name = "AutoClicking", module = require(root:WaitForChild("features"):WaitForChild("AutoClicking")) :: any },
	{ name = "StatsHud", module = require(root:WaitForChild("features"):WaitForChild("StatsHud")) :: any },
	{ name = "PadVisuals", module = require(root:WaitForChild("world"):WaitForChild("PadVisuals")) :: any },
	-- The layer first, then what puts bubbles on it.
	{ name = "BubbleLayer", module = require(root:WaitForChild("ui"):WaitForChild("BubbleLayer")) :: any },
	{ name = "Bubbling", module = require(root:WaitForChild("features"):WaitForChild("Bubbling")) :: any },
	-- Fighting in the Stages: its HUD pieces first, then the feature.
	{ name = "CombatHud", module = require(root:WaitForChild("ui"):WaitForChild("CombatHud")) :: any },
	{ name = "DeathScreen", module = require(root:WaitForChild("ui"):WaitForChild("DeathScreen")) :: any },
	{ name = "Fighting", module = require(root:WaitForChild("features"):WaitForChild("Fighting")) :: any },
	-- The run: its banner first, then what drives it.
	{ name = "Banner", module = require(root:WaitForChild("ui"):WaitForChild("Banner")) :: any },
	{ name = "Journeying", module = require(root:WaitForChild("features"):WaitForChild("Journeying")) :: any },
	-- TELEPORT: the panel first, then the button's feature.
	{ name = "TeleportPanel", module = require(root:WaitForChild("ui"):WaitForChild("TeleportPanel")) :: any },
	{ name = "Teleporting", module = require(root:WaitForChild("features"):WaitForChild("Teleporting")) :: any },
	-- Upgrades (Phase 5).
	{ name = "UpgradesPanel", module = require(root:WaitForChild("ui"):WaitForChild("UpgradesPanel")) :: any },
	{ name = "Upgrading", module = require(root:WaitForChild("features"):WaitForChild("Upgrading")) :: any },
	-- Brainrots (Phase 6): the podiums' E buttons.
	{ name = "Brainrotting", module = require(root:WaitForChild("features"):WaitForChild("Brainrotting")) :: any },
	-- Pets (Phase 7): panels and moments first, then the feature; followers.
	{ name = "PetsPanel", module = require(root:WaitForChild("ui"):WaitForChild("PetsPanel")) :: any },
	{ name = "PetMoments", module = require(root:WaitForChild("ui"):WaitForChild("PetMoments")) :: any },
	{ name = "Petting", module = require(root:WaitForChild("features"):WaitForChild("Petting")) :: any },
	{ name = "PetFollowers", module = require(root:WaitForChild("world"):WaitForChild("PetFollowers")) :: any },
	-- Titles (Phase 7): the panel first, then the feature; the tags over heads.
	{ name = "TitlesPanel", module = require(root:WaitForChild("ui"):WaitForChild("TitlesPanel")) :: any },
	{ name = "Titling", module = require(root:WaitForChild("features"):WaitForChild("Titling")) :: any },
	{ name = "TitleTags", module = require(root:WaitForChild("world"):WaitForChild("TitleTags")) :: any },
	-- Trails (Phase 7): the panel first, then the feature; the ribbons.
	{ name = "TrailsPanel", module = require(root:WaitForChild("ui"):WaitForChild("TrailsPanel")) :: any },
	{ name = "Trailing", module = require(root:WaitForChild("features"):WaitForChild("Trailing")) :: any },
	{ name = "TrailVisuals", module = require(root:WaitForChild("world"):WaitForChild("TrailVisuals")) :: any },
	-- Potions (Phase 8): the pills under the counters, then the feature.
	{ name = "PotionHud", module = require(root:WaitForChild("ui"):WaitForChild("PotionHud")) :: any },
	{ name = "Boosting", module = require(root:WaitForChild("features"):WaitForChild("Boosting")) :: any },
	-- Daily login and playtime rewards (Phase 8): the panel, then the feature.
	{ name = "RewardsPanel", module = require(root:WaitForChild("ui"):WaitForChild("RewardsPanel")) :: any },
	{ name = "Rewarding", module = require(root:WaitForChild("features"):WaitForChild("Rewarding")) :: any },
	-- Quests (Phase 8): the panel, then the feature.
	{ name = "QuestsPanel", module = require(root:WaitForChild("ui"):WaitForChild("QuestsPanel")) :: any },
	{ name = "Questing", module = require(root:WaitForChild("features"):WaitForChild("Questing")) :: any },
	-- Settings (Phase 8): the panel, then the feature.
	{ name = "SettingsPanel", module = require(root:WaitForChild("ui"):WaitForChild("SettingsPanel")) :: any },
	{ name = "Configuring", module = require(root:WaitForChild("features"):WaitForChild("Configuring")) :: any },
	-- The FEEDBACK totem (Phase 10): the window, then the feature.
	{ name = "FeedbackPanel", module = require(root:WaitForChild("ui"):WaitForChild("FeedbackPanel")) :: any },
	{ name = "Feedbacking", module = require(root:WaitForChild("features"):WaitForChild("Feedbacking")) :: any },
	-- The ranking boards on the map (Phase 10).
	{ name = "RankingBoards", module = require(root:WaitForChild("world"):WaitForChild("RankingBoards")) :: any },
	-- The SHOP (Phase 9).
	{ name = "ShopPanel", module = require(root:WaitForChild("ui"):WaitForChild("ShopPanel")) :: any },
	{ name = "Shopping", module = require(root:WaitForChild("features"):WaitForChild("Shopping")) :: any },
	-- The Brainrots alive on their podiums (Phase 11; cosmetic).
	{ name = "BrainrotIdle", module = require(root:WaitForChild("world"):WaitForChild("BrainrotIdle")) :: any },
	-- Cosmetic only: no other module reads the day/night state.
	{ name = "DayNight", module = require(root:WaitForChild("world"):WaitForChild("DayNight")) :: any },
}

Bootstrap.run(modules)
print(`[Client] started ({#modules} modules)`)
