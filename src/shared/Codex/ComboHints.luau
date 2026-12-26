--!strict
-- Combo Codex pages and hints (Earl, 2026-12-20: "hints grow with your roster").
--   Found combo   -> a page: name, rule, payoff hero, and which of your heroes can do the setup.
--   Missing combo -> a hint. Until you own the payoff hero it shows only the setup line (as before).
--                    Once you own them, it names them and lists your heroes who can do the setup.
-- Reads only what the client view already has (view.combos, view.heroes). No save data.

local Shared = script.Parent.Parent
local Lore = require(Shared:WaitForChild("Codex"):WaitForChild("Lore"))
local HeroData = require(Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local Evolutions = require(Shared:WaitForChild("Combat"):WaitForChild("Evolutions"))

export type Setup = { words: { string }?, ability: boolean?, hero: string? }
export type Hint = { stage: "setup" | "hero", title: string, lines: { string }, setupHeroes: { string } }
export type Page = { name: string, rule: string, hero: string, heroName: string, setupHeroes: { string } }

local ComboHints = {}

local DEBUFFS = { "Burn", "Poison", "Mark", "Chill" }
local ANY_EFFECT = { "Burn", "Poison", "Mark", "Chill", "Shield", "Regen", "Rally", "Heal" }

-- What a hero needs to supply each combo's setup (Lore.COMBOS[i].setup in words).
-- words: the hero's passive or ability text uses one of these effect words.
ComboHints.SETUP = {
	["Kindling"] = { words = { "Burn" } },
	["Set It Off"] = { words = { "Burn" } },
	["Cold Snap"] = { words = { "Chill" } },
	["Shatter"] = { words = { "Chill" } },
	["On the Trail"] = { words = { "Mark" } },
	["One More"] = { words = { "Mark" } },
	["Outbreak"] = { words = { "Poison" } },
	["Bad Medicine"] = { words = { "Poison" } },
	["Solid Ground"] = { words = { "Shield" } },
	["Safe Challenge"] = { words = { "Shield" } },
	["Spillover"] = { words = { "Heal", "Regen" } },
	["Live Wire"] = { words = DEBUFFS },
	["Pass It On"] = { words = ANY_EFFECT },
	["Piled High"] = { words = DEBUFFS },
	["Second Verse"] = { ability = true },
	["Comeback"] = { hero = "Timekeeper" },
} :: { [string]: Setup }

local function heroDef(id: any): any
	if type(id) ~= "string" then
		return nil
	end
	local def = (HeroData :: any)[id]
	if type(def) == "table" and type(def.passive) == "table" then
		return def
	end
	return nil
end

local function heroText(def: any): string
	local texts = { tostring(def.passive.text or "") }
	if type(def.abilities) == "table" then
		for _, ability in def.abilities do
			if type(ability) == "table" then
				table.insert(texts, tostring(ability.text or ""))
			end
		end
	end
	return table.concat(texts, " ")
end

-- newEffect: an effect this player's copy of the hero gives because of its evolution.
local function canSetUp(setup: Setup, id: string, def: any, newEffect: string?): boolean
	if setup.hero then
		return id == setup.hero
	end
	if setup.ability then
		return type(def.abilities) == "table" and #def.abilities > 0
	end
	-- "while I have a Shield" means the hero wants one, and "Give myself a Shield" helps no one else.
	local all = string.gsub(heroText(def), "have an? %a+", "")
	all = string.gsub(all, "[Gg]ive myself[^.]*", "") .. " "
	local words: { string } = setup.words or {}
	if newEffect and table.find(words, newEffect) then
		return true
	end
	for _, word in words do
		-- The word or its "-s" form, so "Burns" and "Shields" count but "Marked enemies" and "Burning" don't:
		-- those describe a target someone else set up.
		if string.find(all, "%f[%a]" .. word .. "s?%f[%A]") then
			return true
		end
	end
	return false
end

-- Hero ids the player owns, from view.heroes ({ { id = ..., evo = ... }, ... }), each with the effect its evolution
-- adds ("" for none). Junk entries are skipped.
local function owned(heroes: any): { [string]: string }
	local set = {}
	if type(heroes) == "table" then
		for _, entry in heroes do
			local id = if type(entry) == "table" then entry.id else nil
			if heroDef(id) then
				set[id] = Evolutions.newEffect(id, entry.evo) or ""
			end
		end
	end
	return set
end

-- Your heroes who can do this combo's setup, sorted by name. The payoff hero never counts.
local function setupHeroes(combo: Lore.Combo, mine: { [string]: string }): { string }
	local setup = ComboHints.SETUP[combo.name]
	local list = {}
	if setup then
		for id, newEffect in mine do
			local def = heroDef(id)
			if id ~= combo.hero and def and canSetUp(setup, id, def, newEffect) then
				table.insert(list, id)
			end
		end
	end
	table.sort(list, function(a, b)
		local na, nb = (HeroData :: any)[a].name, (HeroData :: any)[b].name
		return if na == nb then a < b else na < nb
	end)
	return list
end

local function nameOf(id: string): string
	local def = heroDef(id)
	return if def and def.name then def.name else id
end

local function isFound(found: any, name: string): boolean
	return type(found) == "table" and found[name] == true
end

local function comboOf(name: any): Lore.Combo?
	return if type(name) == "string" then Lore.combo(name) else nil
end

function ComboHints.names(ids: { string }): string
	local names = {}
	for _, id in ids do
		table.insert(names, nameOf(id))
	end
	return table.concat(names, ", ")
end

-- The hint for a combo the player hasn't found. nil if it is found or unknown.
function ComboHints.hint(name: string, found: any, heroes: any): Hint?
	local combo = comboOf(name)
	if not combo or isFound(found, combo.name) then
		return nil
	end
	local mine = owned(heroes)
	if not mine[combo.hero] then
		return { stage = "setup", title = "???", lines = { combo.setup .. ", then...?" }, setupHeroes = {} }
	end
	local helpers = setupHeroes(combo, mine)
	local lines = { string.format("Try %s. %s, then...?", nameOf(combo.hero), combo.setup) }
	if #helpers > 0 then
		table.insert(lines, "Your heroes who can set it up: " .. ComboHints.names(helpers))
	else
		table.insert(lines, "None of your heroes can set it up yet.")
	end
	return { stage = "hero", title = "???", lines = lines, setupHeroes = helpers }
end

-- The page for a combo the player has found. nil if it is missing or unknown.
function ComboHints.page(name: string, found: any, heroes: any): Page?
	local combo = comboOf(name)
	if not combo or not isFound(found, combo.name) then
		return nil
	end
	return {
		name = combo.name,
		rule = string.format("%s, then %s.", combo.setup, combo.payoff),
		hero = combo.hero,
		heroName = nameOf(combo.hero),
		setupHeroes = setupHeroes(combo, owned(heroes)),
	}
end

return ComboHints
