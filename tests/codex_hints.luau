-- Combo Codex pages and hints (Earl, 2026-12-20: hints grow with your roster).
-- Runs with the other rule tests: `lune run tests/lune/rules`. An error means a check broke.
-- Hero lists below use the shape of view.heroes ({ id, level, stars, ... }); levels and stars are example numbers.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Lore = require(Shared:WaitForChild("Codex"):WaitForChild("Lore"))
local ComboHints = require(Shared:WaitForChild("Codex"):WaitForChild("ComboHints"))
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))

local function own(...: string): { any }
	local list = {}
	for _, id in { ... } do
		table.insert(list, { id = id, level = 1, stars = 1 })
	end
	return list
end
local function has(list: { string }, id: string): boolean
	return table.find(list, id) ~= nil
end

-- What already works stays the same: 16 combos with the approved names, in order.
local NAMES = {
	"Kindling", "Set It Off", "Cold Snap", "Shatter", "On the Trail", "One More", "Outbreak", "Bad Medicine",
	"Solid Ground", "Safe Challenge", "Spillover", "Live Wire", "Pass It On", "Piled High", "Second Verse", "Comeback",
}
assert(#Lore.COMBOS == #NAMES, "still 16 launch combos")
for i, name in NAMES do
	assert(Lore.COMBOS[i].name == name, "combo " .. i .. " is still " .. name)
end

-- Every combo has a setup rule, and every payoff hero exists.
for _, combo in Lore.COMBOS do
	assert(HeroData[combo.hero], combo.name .. ": payoff hero exists")
	assert(ComboHints.SETUP[combo.name], combo.name .. ": has a setup rule")
end

-- Empty roster: every missing combo shows exactly today's line, nothing more.
for _, combo in Lore.COMBOS do
	local hint = ComboHints.hint(combo.name, {}, {})
	assert(hint, combo.name .. ": hint for empty roster")
	assert(hint.stage == "setup", combo.name .. ": empty roster stays at the setup stage")
	assert(hint.title == "???")
	assert(#hint.lines == 1 and hint.lines[1] == combo.setup .. ", then...?", combo.name .. ": old text kept")
end

-- Owning the payoff hero names them and lists which of your heroes can do the setup.
local kindling = ComboHints.hint("Kindling", {}, own("Stoker", "Pyre", "Guard"))
assert(kindling and kindling.stage == "hero", "own Stoker -> hero stage")
assert(string.find(kindling.lines[1], "Stoker", 1, true), "names the payoff hero")
assert(has(kindling.setupHeroes, "Pyre"), "Pyre Burns, so she can set up Kindling")
assert(not has(kindling.setupHeroes, "Stoker"), "the payoff hero never counts as its own setup")
assert(not has(kindling.setupHeroes, "Guard"), "Guard doesn't Burn")
assert(not has(kindling.setupHeroes, "Tracker"), "only heroes you own are listed")

-- Owning a setup hero but not the payoff hero: still the setup stage.
local noPayoff = ComboHints.hint("Kindling", {}, own("Pyre"))
assert(noPayoff and noPayoff.stage == "setup", "setup hero alone doesn't reveal the payoff")

-- Owning the payoff hero with no setup hero: hero stage, says none can do it yet.
local alone = ComboHints.hint("Kindling", {}, own("Stoker"))
assert(alone and alone.stage == "hero" and #alone.setupHeroes == 0)
assert(string.find(alone.lines[2], "None of your heroes", 1, true), "tells you no hero can do the setup yet")

-- Heroes who only use an effect someone else set up don't count as setup.
local shield = ComboHints.hint("Safe Challenge", {}, own("Duelist", "Mason", "Guard"))
assert(shield and has(shield.setupHeroes, "Mason"), "Mason's attacks Shield the weakest ally")
local solid = ComboHints.hint("Solid Ground", {}, own("Mason", "FrostKnight", "Guard"))
assert(solid and not has(solid.setupHeroes, "FrostKnight") and has(solid.setupHeroes, "Guard"), "Frost Knight's Ice Armor only Shields the caster")
local setOff = ComboHints.hint("Set It Off", {}, own("Pyre", "Stoker"))
assert(setOff and has(setOff.setupHeroes, "Stoker"), "Stoker's attacks Burn")

-- An evolution can add an effect the hero doesn't have of its own.
do
	local list = own("Beekeeper", "Lancer", "Herbalist", "Alchemist", "Lamplighter", "Duelist", "Guard")
	local without = ComboHints.hint("Bad Medicine", {}, list)
	assert(without and not has(without.setupHeroes, "Lancer"), "Lancer doesn't Poison on his own")
	list[2].evo = "Dot"
	list[3].evo = "Overflow"
	local with = ComboHints.hint("Bad Medicine", {}, list)
	assert(with and has(with.setupHeroes, "Lancer"), "Lancer's Damage over time Poisons, so he can set up Bad Medicine")
	local safe = ComboHints.hint("Safe Challenge", {}, list)
	assert(safe and has(safe.setupHeroes, "Herbalist"), "Herbalist's Overflow gives Shields")
	list[1].evo = "A" -- an old path id is no option
	assert(ComboHints.hint("Bad Medicine", {}, list))
end

-- Comeback needs Timekeeper; Second Verse needs any ally with an ability.
local comeback = ComboHints.hint("Comeback", {}, own("Brawler", "Timekeeper", "Pyre"))
assert(comeback and comeback.setupHeroes[1] == "Timekeeper" and #comeback.setupHeroes == 1, "only Timekeeper sets up Comeback")
local verse = ComboHints.hint("Second Verse", {}, own("Conductor", "Pyre", "Stoker"))
assert(verse and has(verse.setupHeroes, "Pyre") and not has(verse.setupHeroes, "Stoker"), "Pyre has abilities, Stoker has none")

-- Found combos get a page instead of a hint, and missing ones have no page.
local found = { Kindling = true }
assert(ComboHints.hint("Kindling", found, own("Stoker")) == nil, "found combo shows its page, not a hint")
assert(ComboHints.page("Set It Off", found, own("Pyre")) == nil, "no page for a missing combo")
local page = ComboHints.page("Kindling", found, own("Stoker", "Pyre"))
assert(page and page.name == "Kindling" and page.hero == "Stoker")
assert(page.rule == "Another hero Burns the target, then Stoker's double damage.", "rule text matches the old card")
assert(page.heroName == "Stoker" and has(page.setupHeroes, "Pyre"))

-- Full roster at max level and stars: every combo gets the hero stage, with at least one setup hero.
local everyone = {}
for id, def in HeroData do
	if type(def) == "table" and def.passive then
		table.insert(everyone, { id = id, level = 999, stars = 99 })
	end
end
local foundAll = {}
for _, combo in Lore.COMBOS do
	local hint = ComboHints.hint(combo.name, {}, everyone)
	assert(hint and hint.stage == "hero", combo.name .. ": full roster -> hero stage")
	assert(#hint.setupHeroes > 0, combo.name .. ": someone in the full roster can do the setup")
	foundAll[combo.name] = true
end
for _, combo in Lore.COMBOS do
	assert(ComboHints.page(combo.name, foundAll, everyone), combo.name .. ": page when all found")
end

-- Setup heroes come back sorted by name, so the list doesn't jump around.
local sorted = ComboHints.hint("Kindling", {}, everyone)
assert(sorted)
for i = 2, #sorted.setupHeroes do
	assert(HeroData[sorted.setupHeroes[i - 1]].name <= HeroData[sorted.setupHeroes[i]].name, "sorted by name")
end

-- Bad data from the view (old client, missing fields, junk) never errors.
assert(ComboHints.hint("Nope", {}, {}) == nil, "unknown combo -> nil")
assert(ComboHints.page("Nope", { Nope = true }, {}) == nil)
assert(ComboHints.hint(nil :: any, nil :: any, nil :: any) == nil)
local junk = ComboHints.hint("Kindling", "junk" :: any, { 5, "x", { id = 7 }, { id = "NotAHero" }, { id = "Stoker" } } :: any)
assert(junk and junk.stage == "hero" and #junk.setupHeroes == 0, "junk entries are skipped, real ones still count")
assert(ComboHints.hint("Kindling", { Kindling = "yes" } :: any, {}) ~= nil, "only true counts as found")

print("Codex hint checks passed")
