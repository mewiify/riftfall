-- Sets up a new hero as a draft with TODO placeholders. Guide: docs/NEW-HERO.md
-- lune run tools/new-hero "Snow Fox" Epic DPS [Front|Back|Either] [--dry-run]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local SKILLS = { Common = 0, Rare = 1, Epic = 2, Legendary = 2, Mythic = 3 }
local NEXT = { Common = "Rare", Rare = "Epic", Epic = "Legendary", Legendary = "Mythic", Mythic = "Event" }
local HERO_DATA = "src/shared/Combat/HeroData.luau"
local EVOLUTIONS = "src/shared/Combat/Evolutions.luau"
local ENGINE = "src/shared/Combat/BattleEngine.luau"
local FAST = "tools/balance/fast.c"

local function stop(message: string)
	print("Nothing was changed. " .. message)
	process.exit(1)
end

local args, dryRun = {}, false
for _, arg in process.args do
	if arg == "--dry-run" then
		dryRun = true
	else
		table.insert(args, arg)
	end
end
local name, rarity, role = args[1], args[2], args[3]
local row = args[4] or (if role == "Tank" then "Front" else "Back")
if #args < 3 or #args > 4 then
	stop('Use: lune run tools/new-hero "Snow Fox" Epic DPS [Front|Back|Either] [--dry-run]')
end
if not string.match(name, "^%u[%a ]*%a$") then
	stop("The name needs a capital first letter and only letters and spaces.")
end
if not SKILLS[rarity] then
	stop("Rarity is Common, Rare, Epic, Legendary or Mythic.")
end
if not table.find({ "DPS", "Tank", "Support", "Healer" }, role) then
	stop("Role is DPS, Tank, Support or Healer.")
end
if not table.find({ "Front", "Back", "Either" }, row) then
	stop("Row is Front, Back or Either.")
end
-- "Snow fox" and "Snow Fox" both give SnowFox.
local id = string.gsub(string.gsub(name, " +%a", string.upper), " ", "")
if #id > 22 then
	stop("The name is too long: 22 letters at most.") -- the balance simulator keeps names in 32 characters
end
if not fs.isFile(HERO_DATA) then
	stop("Run this from the repo folder.")
end

-- Every edit is made in memory first and written at the end, so a problem never leaves a hero half set up.
local files: { [string]: string }, crlf = {}, {}
local function open(path: string): string
	if not files[path] then
		local text = fs.readFile(path)
		crlf[path] = string.find(text, "\r\n", 1, true) ~= nil
		files[path] = string.gsub(text, "\r\n", "\n")
	end
	return files[path]
end
local function insertBefore(path: string, marker: string, new: string)
	local text = open(path)
	local at = string.find(text, marker, 1, true)
	if not at or string.find(text, marker, at + 1, true) then
		stop(`{path} has changed: expected this text exactly once, so fix the marker in tools/new-hero.luau:\n{marker}`)
	end
	files[path] = string.sub(text, 1, at - 1) .. new .. string.sub(text, at)
end

local artFolder = "art/HeroSheets/" .. id
for _, path in { HERO_DATA, "src/shared/Combat/EnemyData.luau" } do
	if string.find(open(path), `\n\t{id} = `, 1, true) then
		stop(`{id} already exists in {path}.`)
	end
end
if fs.isDir(artFolder) then
	stop(artFolder .. " already exists.")
end

-- Hero data: stats, passive, skills, draft flag and role
local skills, branches, simIds = "", "", ""
for i = 1, SKILLS[rarity] do
	local skill = id .. "Skill" .. i
	skills ..= `\t\t\{ id = "{skill}", name = "TODO Skill {i}", cooldown = 3, text = "TODO: skill {i} does nothing yet." },\n`
	branches ..= `\telseif id == "{skill}" then\n\t\t-- TODO {id}: write skill {i}\n`
	simIds ..= ` X({skill})`
end
local abilities = if skills == "" then "{}" else "{\n" .. skills .. "\t}"
local shown = if name == id then "" else `, "{name}"`
insertBefore(HERO_DATA, `\n\n\t-- {NEXT[rarity]} ---`, `\n\t-- TODO {id}: health, attack, speed (all 10 for now) and color, then the passive and skills\n`
	.. `\t{id} = hero("{id}", "{rarity}", "{row}", 10, 10, 10, \{ 128, 128, 128 }, \{\n`
	.. `\t\tid = "None", text = "TODO: passive does nothing yet.",\n`
	.. `\t}, {abilities}{shown}),`)
insertBefore(HERO_DATA, "\n\nfor _, def in HeroData do\n\tfill(",
	`\nHeroData.{id}.event = true -- TODO {id}: draft, not in summons. Delete this line to add the hero to the summon pool`)

local data = open(HERO_DATA)
local listAt, listOpen = string.find(data, `\n\t{role} = \{`, 1, true)
local listEnd = listOpen and string.find(data, "}", listOpen, true)
if not listAt or not listEnd then
	stop(`The {role} list in {HERO_DATA} was not found.`)
end
local list = string.sub(data, listOpen + 1, listEnd - 1)
list = if string.find(list, ",%s*$")
	then string.gsub(list, "\n\t$", `\n\t\t"{id}",\n\t`)
	else string.gsub(list, "%s*$", "", 1) .. `, "{id}" `
files[HERO_DATA] = string.sub(data, 1, listOpen) .. list .. string.sub(data, listEnd)

-- Two evolution paths: a passive upgrade for Common and Rare, a new skill from Epic up
local paths = ""
for _, key in { "A", "B" } do
	paths ..= if SKILLS[rarity] < 2
		then `\tpassive("{id}", "{key}", "TODO {id} {key}", "TODO: evolution {key} does nothing yet."),\n`
		else `\tability("{id}", "{key}", "TODO {id} {key}", 4, nil, "TODO: evolution {key} does nothing yet."),\n`
end
insertBefore(EVOLUTIONS, if rarity == "Mythic" then "}\n\n-- Every path by id" else `\t-- {NEXT[rarity]}\n`, paths)

-- A place for each skill's code in the battle engine, and its name in the balance simulator
if skills ~= "" then
	insertBefore(ENGINE, "\telseif Evolutions.Abilities[id] then\n\t\tEvolutions.runAbility(", branches)
	local _, macro = string.find(open(FAST), "\n#define ABILITIES [^\n]*")
	if not macro then
		stop(`The ABILITIES list in {FAST} was not found.`)
	end
	files[FAST] = string.sub(files[FAST], 1, macro) .. simIds .. string.sub(files[FAST], macro + 1)
end

for path, text in files do
	if string.find(path, "%.luau$") then
		local ok, problem = pcall(luau.compile, text)
		if not ok then
			stop(`{path} would not compile: {problem}`)
		end
	end
end

local todo = string.gsub([[
# {name}: still to do

Made by `tools/new-hero` ({rarity} {role}, {row} row). Guide: `docs/NEW-HERO.md`. Delete this file when the list is done.

- [ ] Stats, color, passive and skill texts: `src/shared/Combat/HeroData.luau`
- [ ] Passive and skill code: `src/shared/Combat/BattleEngine.luau`
- [ ] Both evolution paths: `src/shared/Combat/Evolutions.luau`
- [ ] Strength, and the effects it gives and wants, for auto-fill: `src/shared/Progression/Rules.luau`
- [ ] The same passive and skills in the balance simulator: `tools/balance/fast.c`
- [ ] Approved backstory: `src/shared/Codex/Backstories.luau`
- [ ] Portrait: `art/UnitPortraits/{id}.png` plus its line in `Focus.json`, then `Compose.cjs`
- [ ] Battle sheets in this folder, uploaded ids in `src/client/ArtImages.luau`, module `src/client/{id}Art`, id in `src/client/HeroArt.luau`
- [ ] Card and summon pictures: `src/client/HubView/SheetIndex.luau` and `src/client/SummonResults/SheetIndex.luau`
- [ ] Last, once approved: delete the `HeroData.{id}.event = true` line
]], "{(%a+)}", { id = id, name = name, rarity = rarity, role = role, row = row })

if dryRun then
	print(`Dry run: {id} would be set up fine. Nothing was changed.`)
	return
end
for path, text in files do
	if path ~= "src/shared/Combat/EnemyData.luau" then
		fs.writeFile(path, if crlf[path] then (string.gsub(text, "\n", "\r\n")) else text)
	end
end
fs.writeDir(artFolder)
fs.writeFile(artFolder .. "/TODO.md", todo)
print(`{name} ({rarity} {role}) is set up as a draft and is not in summons.\nWhat is left: {artFolder}/TODO.md\nFind every placeholder: git grep -n TODO`)
