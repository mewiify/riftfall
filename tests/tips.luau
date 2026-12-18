-- Checks for src/shared/Progression/Tips.luau (first-time tip pop-ups). Run: lune run tests/lune/rules
local Tips = require("../src/shared/Progression/Tips")
local Effects = require("../src/shared/Combat/Effects")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Every tip has a title and short, finished text with no unfilled format slots
for id, tip in Tips.LIST do
	check("title " .. id, type(tip.title) == "string" and #tip.title > 0 and #tip.title <= 30)
	check("text " .. id, type(tip.text) == "string" and #tip.text >= 20 and #tip.text <= 260)
	check("filled " .. id, not tip.text:find("%%[sd]") and not tip.text:find("{"))
	check("one space " .. id, not tip.text:find("^%s") and not tip.text:find("  "))
end

-- Every battle effect has a tip, and every event and screen points at a real tip
for name in Effects.Info do
	check("effect tip " .. name, Tips.LIST["effect" .. name] ~= nil)
end
for event, id in Tips.EFFECT_EVENTS do
	check("event " .. event, Tips.valid(id))
end
for panel, id in Tips.PANELS do
	check("panel " .. panel, Tips.valid(id))
end
for _, id in Tips.TAUGHT_BY_TUTORIAL do
	check("tutorial " .. id, Tips.valid(id))
end

-- The server only accepts known ids
check("valid", Tips.valid("tower"))
check("unknown", not Tips.valid("nope") and not Tips.valid(5) and not Tips.valid(nil))
check("count", Tips.count() >= 20)

assert(fails == 0, fails .. " tips check(s) failed")
print("tips: all checks passed")
