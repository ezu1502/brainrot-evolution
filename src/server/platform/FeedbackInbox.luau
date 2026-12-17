--!strict
--[[
	Where the FEEDBACK totem's messages are kept (Phase 10, decided
	2026-12-17): one DataStore of the experience, one entry per player per
	UTC day, keyed "<day>_<UserId>" (the UserId is also given to Roblox, so
	a player's data can be erased on request). Value: { userId, name, day,
	at, text }. Only the developer reads them; they are never shown to other
	players.

	  FeedbackInbox.save(player, day, text) -> boolean   (yields; the server)
	  FeedbackInbox.list(day) -> { entry }   the messages of a UTC day
	  FeedbackInbox.print(daysBack?)   the messages of today and the days
	                                   before, in the Output

	To read them, with the experience's API access on (Studio, Edit mode or
	Play, Command Bar):
	  require(game.ServerScriptService.Server.platform.FeedbackInbox).print(7)
]]

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "Feedback_v1"
local DAY = 86400

local FeedbackInbox = {}

local store: DataStore? = nil
local function storeOf(): DataStore
	if store == nil then
		store = DataStoreService:GetDataStore(STORE_NAME)
	end
	return store :: DataStore
end

function FeedbackInbox.keyOf(day: number, userId: number): string
	return `{day}_{userId}`
end

function FeedbackInbox.save(player: Player, day: number, text: string): boolean
	local entry = { userId = player.UserId, name = player.Name, day = day, at = os.time(), text = text }
	local ok, problem = pcall(function()
		storeOf():SetAsync(FeedbackInbox.keyOf(day, player.UserId), entry, { player.UserId })
	end)
	if not ok then
		warn(`[Feedback] not stored: {problem}`)
	end
	return ok
end

function FeedbackInbox.list(day: number): { any }
	local entries = {}
	local pages = storeOf():ListKeysAsync(`{day}_`)
	while true do
		for _, key in pages:GetCurrentPage() do
			local ok, value = pcall(function()
				return storeOf():GetAsync(key.KeyName)
			end)
			if ok and type(value) == "table" then
				table.insert(entries, value)
			end
		end
		if pages.IsFinished then
			break
		end
		pages:AdvanceToNextPageAsync()
	end
	return entries
end

function FeedbackInbox.print(daysBack: number?)
	local today = math.floor(os.time() / DAY)
	local count = 0
	for day = today, today - math.max(0, daysBack or 0), -1 do
		for _, entry in FeedbackInbox.list(day) do
			count += 1
			print(`[{os.date("!%Y-%m-%d %H:%M", entry.at)} UTC] {entry.name} ({entry.userId}):\n{entry.text}\n`)
		end
	end
	print(`[Feedback] {count} message(s)`)
end

return table.freeze(FeedbackInbox)
