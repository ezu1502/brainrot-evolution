--!strict
--[[
	What counts as a strike inside a Stage:
	  light  a world click: left mouse button, a touch or the gamepad's right
	         trigger (the same input as a click for Power; both happen)
	  heavy  a short right-click: pressed and released quickly without moving
	         the mouse (dragging with the right button keeps turning the
	         camera), or the gamepad's left trigger. Touch screens use the
	         Heavy button on the HUD.
	Input already used by the interface is ignored.

	  StrikeInput.connect(onLight, onHeavy)
	  StrikeInput.isTap(downAt, upAt, downPosition, upPosition) -> boolean
	      whether a right-button press was a tap (exposed for tests)
]]

local UserInputService = game:GetService("UserInputService")

local StrikeInput = {}

-- A right-button press counts as a tap if released this soon ...
local TAP_TIME = 0.3
-- ... and the pointer moved less than this many pixels.
local TAP_MOVE = 6

StrikeInput.TAP_TIME = TAP_TIME
StrikeInput.TAP_MOVE = TAP_MOVE

local LIGHT_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

function StrikeInput.isTap(downAt: number, upAt: number, downPosition: Vector2, upPosition: Vector2): boolean
	return upAt - downAt <= TAP_TIME and (upPosition - downPosition).Magnitude < TAP_MOVE
end

function StrikeInput.connect(onLight: () -> (), onHeavy: () -> ())
	local pressedAt: number? = nil
	local pressedPosition = Vector2.zero

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if LIGHT_INPUTS[input.UserInputType] or input.KeyCode == Enum.KeyCode.ButtonR2 then
			onLight()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			pressedAt = os.clock()
			pressedPosition = UserInputService:GetMouseLocation()
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
			onHeavy()
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton2 then
			return
		end
		local downAt = pressedAt
		pressedAt = nil
		if downAt and StrikeInput.isTap(downAt, os.clock(), pressedPosition, UserInputService:GetMouseLocation()) then
			onHeavy()
		end
	end)
end

return table.freeze(StrikeInput)
