--!strict
--[[
	What the PlayerState remote carries (Phase 6, step 1): the status always
	in full, and the data either in full or as the sections that changed since
	the previous message. The server is the only source of the data; the
	client only rebuilds the server's copy and never changes it.

	A section counts as changed when its table is not the very same one sent
	before: PlayerSessions keeps every section an update did not declare as
	the same (frozen) table, so a click resends `stats` and nothing else.

	  StateDelta.encoder() -> Encoder          one per player, on the server
	    encoder.encode(view, full) -> Payload  `full` forces the whole data
	  StateDelta.decode(seq?, data?, payload) -> (ok, data?, seq?)
	    on the client: the data the payload leaves, or ok = false when it
	    does not follow the last one received (then ask for a full sync)

	Payload: { status, reason?, retryIn?, seq,
	           full = true, data? }                 the whole data (or none)
	       | { status, reason?, retryIn?, seq, after,
	           changed = { [section]: value }?,
	           removed = { section }? }            changes since `after`
]]

export type View = {
	status: string,
	reason: string?,
	retryIn: number?,
	data: any,
}

export type Encoder = {
	read encode: (view: View, full: boolean) -> { [string]: any },
}

local StateDelta = {}

function StateDelta.encoder(): Encoder
	local seq = 0
	local lastData: any = nil

	local function encode(view: View, full: boolean): { [string]: any }
		seq += 1
		local data = view.data
		local payload: { [string]: any } = {
			status = view.status,
			reason = view.reason,
			retryIn = view.retryIn,
			seq = seq,
		}
		if full or data == nil or lastData == nil then
			payload.full = true
			payload.data = data
		else
			payload.after = seq - 1
			local changed: { [string]: any } = {}
			local anyChanged = false
			for name, section in data do
				if not rawequal(section, lastData[name]) then
					changed[name] = section
					anyChanged = true
				end
			end
			local removed: { string } = {}
			for name in lastData do
				if data[name] == nil then
					table.insert(removed, name)
				end
			end
			if anyChanged then
				payload.changed = changed
			end
			if #removed > 0 then
				payload.removed = removed
			end
		end
		lastData = data
		return payload
	end

	return table.freeze({ encode = encode })
end

-- The data a payload leaves on the client. ok = false: it does not follow
-- what was received before (or is malformed), so nothing is applied.
function StateDelta.decode(seq: number?, data: any, payload: any): (boolean, any, number?)
	if type(payload) ~= "table" or type(payload.seq) ~= "number" then
		return false, nil, nil
	end
	if payload.full == true then
		local whole = payload.data
		if whole ~= nil and type(whole) ~= "table" then
			return false, nil, nil
		end
		return true, whole, payload.seq
	end
	if seq == nil or data == nil or payload.after ~= seq then
		return false, nil, nil
	end
	local changed = payload.changed
	local removed = payload.removed
	if (changed ~= nil and type(changed) ~= "table") or (removed ~= nil and type(removed) ~= "table") then
		return false, nil, nil
	end
	local rebuilt = table.clone(data)
	for name, section in changed or {} do
		if type(name) ~= "string" then
			return false, nil, nil
		end
		rebuilt[name] = section
	end
	for _, name in removed or {} do
		rebuilt[name] = nil
	end
	return true, rebuilt, payload.seq
end

return table.freeze(StateDelta)
