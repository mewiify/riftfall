-- Checks for src/client/ControllerRules.luau (controller cursor). Run: lune run tests/lune/rules
local ControllerRules = require("../src/shared/ControllerRules")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Any controller wakes the cursor with A, X, Y, shoulders or the d-pad
for _, pad in { "Gamepad1", "Gamepad2", "Gamepad8" } do
	for _, key in { "ButtonA", "ButtonX", "ButtonY", "ButtonL1", "ButtonR2", "DPadUp", "ButtonStart" } do
		check(pad .. " " .. key, ControllerRules.wakes(pad, key, false, false))
	end
end
-- B and Select close or steer it, so they never bring it back
check("B stays off", not ControllerRules.wakes("Gamepad1", "ButtonB", false, false))
check("select stays off", not ControllerRules.wakes("Gamepad1", "ButtonSelect", false, false))
-- Mouse, keyboard and touch never turn it on
for _, kind in { "Keyboard", "MouseButton1", "MouseMovement", "Touch", "TextInput", "None" } do
	check("not " .. kind, not ControllerRules.wakes(kind, "Space", false, false))
end
-- Already on, or the loading screen is up: nothing to do
check("already on", not ControllerRules.wakes("Gamepad1", "ButtonA", true, false))
check("loading", not ControllerRules.wakes("Gamepad1", "ButtonA", false, true))
-- Stick drift doesn't wake it, a real push does
check("drift", not ControllerRules.stickWakes(0.1, 0.2))
check("push", ControllerRules.stickWakes(0.6, 0))
check("diagonal", ControllerRules.stickWakes(-0.3, -0.3))
check("isGamepad", ControllerRules.isGamepad("Gamepad3") and not ControllerRules.isGamepad("Keyboard"))

assert(fails == 0, fails .. " controller check(s) failed")
print("controller: all checks passed")
