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

-- Whatever is listed must be a real hero, listed once, with the release time filled in so the tag ends
local seen = {}
for _, id in NewHeroes.LIST do
	check("listed hero exists " .. id, HeroData[id] ~= nil)
	check("listed once " .. id, not seen[id])
	seen[id] = true
end
-- Release heroes never get the tag: none may be listed, and every one is a real hero
local release = {}
for _, id in NewHeroes.RELEASE do
	check("release hero exists " .. id, HeroData[id] ~= nil)
	check("release hero listed once " .. id, not release[id])
	release[id] = true
end
for _, id in NewHeroes.LIST do
	check("only Update 1 heroes are listed, not the release hero " .. id, not release[id])
end
check("a filled list has a release time (SINCE), so the tag ends", #NewHeroes.LIST == 0 or NewHeroes.SINCE ~= nil)
check("two weeks", NewHeroes.DAYS == 14)

-- The rule itself, on a stand-in list
local list, since, launch = NewHeroes.LIST, NewHeroes.SINCE, NewHeroes.RELEASE
NewHeroes.RELEASE = { "Pyre" }
NewHeroes.LIST, NewHeroes.SINCE = { "Guard", "Pyre" }, nil
check("listed is new", NewHeroes.isNew("Guard", 0))
check("others are not", not NewHeroes.isNew("Lancer", 0))
check("a release hero is never new, even when listed", not NewHeroes.isNew("Pyre", 0))
check("no end without a release time", NewHeroes.ends() == nil)
NewHeroes.SINCE = 1000
local stop = 1000 + 14 * 86400
check("end is two weeks on", NewHeroes.ends() == stop)
check("not new before release", not NewHeroes.isNew("Guard", 999))
check("new at release", NewHeroes.isNew("Guard", 1000))
check("new on the last second", NewHeroes.isNew("Guard", stop - 1))
check("not new after two weeks", not NewHeroes.isNew("Guard", stop))
NewHeroes.LIST = {}
check("empty list tags nobody", not NewHeroes.isNew("Guard", 1000))
NewHeroes.LIST, NewHeroes.SINCE, NewHeroes.RELEASE = list, since, launch

if fails > 0 then
	error(fails .. " new hero tag checks failed")
end
print("new hero tag: all checks passed")
