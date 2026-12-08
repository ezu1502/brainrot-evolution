--!strict
--[[
	Training Pad rules, shared by the server (which decides the active pad and
	applies it) and the client (prediction and, later, the pad signs).

	Each pad has a number, 1 to 12 (the `Index` attribute of a TrainingPad
	model in the map), and a row in Balance.trainingPads: the Rebirths that
	unlock it and the multiplier a click gets while standing on it. A locked or
	unknown pad multiplies by 1.

	  Pads.default                       from Balance.trainingPads
	  Pads.new(list) / Pads.validate(list)

	  rules.count                        how many pads there are
	  rules.requiredRebirths(index)      nil for an unknown pad
	  rules.isUnlocked(index, rebirths)
	  rules.bestUnlocked(rebirths)       the highest unlocked pad, or nil
	  rules.multiplierFor(index?, rebirths) -> BigNum

	  Pads.contains(zone, size, point)   is a point inside a pad's zone box
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

type BigNum = BigNum.BigNum

export type Rules = {
	read count: number,
	read requiredRebirths: (index: number) -> number?,
	read isUnlocked: (index: number, rebirths: number) -> boolean,
	read bestUnlocked: (rebirths: number) -> number?,
	read multiplierFor: (index: number?, rebirths: number) -> BigNum,
}

local Pads = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Returns nil if the list is valid, otherwise the reason.
function Pads.validate(list: unknown): string?
	if type(list) ~= "table" then
		return "the pad list must be a table"
	end
	local pads = list :: { any }
	if #pads == 0 then
		return "the pad list is empty"
	end
	local previousRebirths, previousMultiplier = -1, 1
	for index, pad in pads do
		if type(pad) ~= "table" then
			return `pad {index} must be a table`
		end
		local rebirths, multiplier = pad.rebirths, pad.multiplier
		if not isFinite(rebirths) or rebirths < 0 or rebirths % 1 ~= 0 then
			return `pad {index}: rebirths must be a whole number >= 0`
		end
		if not isFinite(multiplier) or multiplier <= 1 then
			return `pad {index}: multiplier must be a finite number > 1`
		end
		-- A later pad is harder to unlock and better: a typo shows up here.
		if rebirths <= previousRebirths then
			return `pad {index}: rebirths must be above the previous pad's`
		end
		if multiplier <= previousMultiplier then
			return `pad {index}: multiplier must be above the previous pad's`
		end
		previousRebirths, previousMultiplier = rebirths, multiplier
	end
	return nil
end

-- Raises with the reason if the list is invalid.
function Pads.new(list: any): Rules
	local problem = Pads.validate(list)
	if problem then
		error(`Pads.new: {problem}`, 2)
	end
	local required: { number } = {}
	local multipliers: { BigNum } = {}
	for index, pad in list :: { any } do
		required[index] = pad.rebirths
		multipliers[index] = BigNum.fromNumber(pad.multiplier)
	end

	local function requiredRebirths(index: number): number?
		return required[index]
	end

	local function isUnlocked(index: number, rebirths: number): boolean
		local needed = required[index]
		return needed ~= nil and rebirths >= needed
	end

	-- Requirements grow from pad to pad, so the last one reached is the best.
	local function bestUnlocked(rebirths: number): number?
		for index = #required, 1, -1 do
			if rebirths >= required[index] then
				return index
			end
		end
		return nil
	end

	local function multiplierFor(index: number?, rebirths: number): BigNum
		if index and isUnlocked(index, rebirths) then
			return multipliers[index]
		end
		return BigNum.ONE
	end

	return table.freeze({
		count = #required,
		requiredRebirths = requiredRebirths,
		isUnlocked = isUnlocked,
		bestUnlocked = bestUnlocked,
		multiplierFor = multiplierFor,
	})
end

-- Whether a point is inside the box of that CFrame and Size (rotation and
-- all). Edges count as inside.
function Pads.contains(zone: CFrame, size: Vector3, point: Vector3): boolean
	local offset = zone:PointToObjectSpace(point)
	return math.abs(offset.X) <= size.X / 2 and math.abs(offset.Y) <= size.Y / 2 and math.abs(offset.Z) <= size.Z / 2
end

Pads.default = Pads.new(Balance.trainingPads)

return table.freeze(Pads)
