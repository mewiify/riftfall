--!strict
-- When the controller cursor should be on (plan task: controller). Pure rules, no Roblox calls, so
-- tests can check them. src/client/ControllerUI.client.luau does the switching.
--
-- Riftfall is all menus and taps, so a controller drives a cursor (Roblox's gamepad virtual
-- cursor): the left stick moves it and A taps whatever is under it, which works with every screen
-- without changing them. Pressing B turns the Roblox cursor off; the next controller press turns
-- it back on. Touching the mouse, keyboard or screen leaves it off until the controller is used again.

local ControllerRules = {}

-- Input kinds, by name, so this file needs no Enum: "Gamepad1".."Gamepad8", "Keyboard",
-- "MouseMovement", "MouseButton1", "Touch" and so on.
function ControllerRules.isGamepad(kind: string): boolean
	return string.sub(kind, 1, 7) == "Gamepad"
end

-- Buttons that only steer the cursor or close it. Pressing them should not switch it back on.
local QUIET = { ButtonB = true, ButtonSelect = true }

-- True when this input should switch the cursor on.
-- kind: the input type's name. key: the key code's name. cursorOn: is it on already.
-- loading: the loading screen is up (it takes controller presses itself).
function ControllerRules.wakes(kind: string, key: string, cursorOn: boolean, loading: boolean): boolean
	if cursorOn or loading or not ControllerRules.isGamepad(kind) then
		return false
	end
	return not QUIET[key]
end

-- Moving the stick a little (drift) shouldn't wake the cursor.
ControllerRules.STICK_DEADZONE = 0.35
function ControllerRules.stickWakes(x: number, y: number): boolean
	return math.sqrt(x * x + y * y) >= ControllerRules.STICK_DEADZONE
end

return ControllerRules
