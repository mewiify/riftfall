-- Checks for src/shared/Progression/NewHeroes.luau, the NEW tag on heroes from the latest update (Update 1).
-- Run: lune run tests/lune/rules
local NewHeroes = require("../src/shared/Progression/NewHeroes")
local HeroData = require("../src/shared/Combat/HeroData")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

-- Whatever is listed must be a real hero, listed once
local seen = {}
for _, id in NewHeroes.LIST do
	check("listed hero exists " .. id, HeroData[id] ~= nil)
	check("listed once " .. id, not seen[id])
	seen[id] = true
end

-- The rule itself, on a stand-in list
local list, ends = NewHeroes.LIST, NewHeroes.UNTIL
NewHeroes.LIST, NewHeroes.UNTIL = { "Guard" }, nil
check("listed is new", NewHeroes.isNew("Guard", 0))
check("others are not", not NewHeroes.isNew("Pyre", 0))
NewHeroes.UNTIL = 1000
check("new before the end", NewHeroes.isNew("Guard", 999))
check("not new after the end", not NewHeroes.isNew("Guard", 1000))
NewHeroes.LIST = {}
check("empty list tags nobody", not NewHeroes.isNew("Guard", 0))
NewHeroes.LIST, NewHeroes.UNTIL = list, ends

if fails > 0 then
	error(fails .. " new hero tag checks failed")
end
print("new hero tag: all checks passed")
