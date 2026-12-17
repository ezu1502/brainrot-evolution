-- Tests for the ranking boards on the map (Phase 10, step 2): what a board
-- shows (client state/RankingView) and the board drawn on a part of the
-- test's own (client world/RankingBoards).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local NumberFormat = require(shared.core.NumberFormat)
	local Labels = require(shared.content.Labels)
	local Rankings = require(shared.rules.Rankings)
	local Stats = require(shared.rules.Stats)
	local RankingView = require(client.state.RankingView)
	local expect = t.expect

	local top = Rankings.default.top()

	t.test("a board's rows, values and the player's place (or 50+)", function()
		local entries = {
			{ u = 1, n = "Ana", s = Rankings.encodePower(BigNum.new(8.42, 18)) },
			{ u = 7, n = "Me", s = Rankings.encodePower(BigNum.fromNumber(64045)) },
		}
		local data = Schema.default(1)
		Stats.setPower(data, BigNum.fromNumber(64045))
		local board = RankingView.board("power", entries, 7, data)
		expect.equal(board.title, Labels.ranking.titles.power)
		expect.equal(#board.rows, 2)
		expect.equal(board.rows[1].value, NumberFormat.short(BigNum.new(8.42, 18)))
		expect.truthy(board.rows[2].me)
		expect.equal(board.youRank, string.format(Labels.ranking.place, 2))
		expect.equal(board.youValue, NumberFormat.short(BigNum.fromNumber(64045)))
		-- Not in the top read: "50+", with the player's own value.
		local outside = RankingView.board("rebirths", { { u = 1, n = "Ana", s = 900 } }, 7, data)
		expect.equal(outside.youRank, string.format(Labels.ranking.outside, top))
		expect.equal(outside.youValue, "0")
		-- Robux Spent reads as Robux; bad rows are skipped.
		Stats.addRobuxSpent(data, 299)
		local robux = RankingView.board("robux", { { u = 3, n = "Big", s = 24870 }, { u = "x", s = 1 }, "junk" }, 7, data)
		expect.equal(#robux.rows, 1)
		expect.equal(robux.rows[1].value, string.format(Labels.ranking.robux, NumberFormat.short(BigNum.fromNumber(24870))))
		expect.equal(robux.youValue, string.format(Labels.ranking.robux, "299"))
		-- Nothing read yet.
		local empty = RankingView.board("power", nil, 7, nil)
		expect.equal(#empty.rows, 0)
		expect.equal(empty.youValue, "0")
	end)

	t.test("a board on its TV: the top in order, and only as many as the top", function()
		local RankingBoards = require(client.world.RankingBoards)
		local model = Instance.new("Model")
		model.Name = "LeaderboardPanel_test"
		model:SetAttribute("Index", 2)
		local anchors = Instance.new("Folder")
		anchors.Name = "Anchors"
		anchors.Parent = model
		local screen = Instance.new("Part")
		screen.Name = "Screen"
		screen.Size = Vector3.new(12.5, 8.5, 0.2)
		screen.Parent = anchors
		RankingBoards.trackForTest(model)
		local entries = {}
		for index = 1, top + 5 do
			table.insert(entries, { u = 1000 + index, n = `P{index}`, s = 1000 - index })
		end
		RankingBoards.receive({ boards = { { id = "rebirths", entries = entries } } })
		local texts = RankingBoards.texts(2) :: any
		expect.equal(texts.id, Rankings.default.boards()[2].id)
		local rows = string.split(texts.rows, ",")
		expect.equal(#rows, top)
		expect.equal(rows[1], `{string.format(Labels.ranking.place, 1)} P1 {NumberFormat.short(BigNum.fromNumber(999))}`)
		expect.equal(texts.you, `{string.format(Labels.ranking.outside, top)} 0`)
		-- A shorter top hides the rows left over.
		RankingBoards.receive({ boards = { { id = "rebirths", entries = { entries[1] } } } })
		expect.equal(#string.split((RankingBoards.texts(2) :: any).rows, ","), 1)
		RankingBoards.untrackForTest(model)
		expect.equal(RankingBoards.texts(2), nil)
		model:Destroy()
	end)
end
