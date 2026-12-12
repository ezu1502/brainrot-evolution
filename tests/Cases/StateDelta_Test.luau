-- Tests for what the PlayerState remote carries (Shared.net.StateDelta):
-- whole data first and on demand, then only the sections that changed; the
-- client rebuilds exactly the server's data or refuses.
return function(t)
	local StateDelta = require(game:GetService("ReplicatedStorage").Shared.net.StateDelta)
	local expect = t.expect

	local function view(data, status)
		return { status = status or "ready", data = data }
	end

	-- What the client has after receiving `payloads` in order.
	local function receive(payloads)
		local seq, data = nil, nil
		for _, payload in payloads do
			local ok, rebuilt, newSeq = StateDelta.decode(seq, data, payload)
			assert(ok, "a payload did not follow the previous one")
			seq, data = newSeq, rebuilt
		end
		return data, seq
	end

	t.test("the first message is whole; then only the changed sections", function()
		local encoder = StateDelta.encoder()
		local meta, pets = { sessionCount = 1 }, { a = 1 }
		local first = encoder.encode(view({ meta = meta, stats = { power = "1e0" }, pets = pets }), false)
		expect.equal(first.full, true)
		local second = encoder.encode(view({ meta = meta, stats = { power = "2e0" }, pets = pets }), false)
		expect.equal(second.full, nil)
		expect.equal(second.after, first.seq)
		expect.truthy(second.changed.stats ~= nil)
		expect.equal(second.changed.meta, nil)
		expect.equal(second.changed.pets, nil)
		local data = receive({ first, second })
		expect.equal(data.stats.power, "2e0")
		expect.equal(data.meta.sessionCount, 1)
		expect.equal(data.pets.a, 1)
	end)

	t.test("nothing changed: only the status goes", function()
		local encoder = StateDelta.encoder()
		local data = { meta = {}, stats = {} }
		local first = encoder.encode(view(data), false)
		local second = encoder.encode(view(data, "paused"), false)
		expect.equal(second.changed, nil)
		expect.equal(second.status, "paused")
		expect.truthy(receive({ first, second }) ~= nil)
	end)

	t.test("a removed section is removed on the client", function()
		local encoder = StateDelta.encoder()
		local meta = {}
		local first = encoder.encode(view({ meta = meta, old = { x = 1 } }), false)
		local second = encoder.encode(view({ meta = meta }), false)
		expect.equal(second.removed[1], "old")
		expect.equal(receive({ first, second }).old, nil)
	end)

	t.test("a forced message, no data or new data are whole", function()
		local encoder = StateDelta.encoder()
		local meta = {}
		encoder.encode(view({ meta = meta }), false)
		expect.equal(encoder.encode(view({ meta = meta }), true).full, true)
		local none = encoder.encode(view(nil, "failed"), false)
		expect.equal(none.full, true)
		expect.equal(none.data, nil)
		expect.equal(encoder.encode(view({ meta = meta }), false).full, true)
	end)

	t.test("the client refuses a message that does not follow", function()
		local encoder = StateDelta.encoder()
		local meta = {}
		local first = encoder.encode(view({ meta = meta, stats = { n = 1 } }), false)
		local second = encoder.encode(view({ meta = meta, stats = { n = 2 } }), false)
		local third = encoder.encode(view({ meta = meta, stats = { n = 3 } }), false)
		local _, seq = receive({ first })
		-- `second` was missed: `third` must not be applied.
		local ok = StateDelta.decode(seq, { meta = meta, stats = { n = 1 } }, third)
		expect.falsy(ok)
		-- Nothing received yet: only a whole message is accepted.
		expect.falsy((StateDelta.decode(nil, nil, second)))
		-- Malformed payloads.
		expect.falsy((StateDelta.decode(nil, nil, nil)))
		expect.falsy((StateDelta.decode(nil, nil, { full = true })))
		expect.falsy((StateDelta.decode(1, {}, { seq = 2, after = 1, changed = "x" })))
		-- A whole message always puts the client back on the server's data.
		local ok2, data = StateDelta.decode(99, { stale = true }, encoder.encode(view({ meta = meta }), true))
		expect.truthy(ok2)
		expect.equal(data.stale, nil)
	end)
end
