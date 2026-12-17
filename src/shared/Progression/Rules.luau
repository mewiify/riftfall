--!strict
-- Pure core-loop rules shared by server and client (the server is the only one that changes data).

local Config = require(script.Parent.Config)
local HeroData = require(script.Parent.Parent.Combat.HeroData)

local Rules = {}

export type HeroSave = { level: number, stars: number, dupes: number, goldSpent: number, coresSpent: number }
export type Layout = { Front: { string }, Back: { string } }

-- A hero as it is when the player first gets it.
function Rules.newHero(): HeroSave
	return { level = 1, stars = 1, dupes = 0, goldSpent = 0, coresSpent = 0 }
end

-- Gives one copy of a hero. Returns true if it is new, false if it became a duplicate.
function Rules.grantHero(heroes: { [string]: HeroSave }, id: string): boolean
	local owned = heroes[id]
	if owned then
		owned.dupes += 1
		return false
	end
	heroes[id] = Rules.newHero()
	return true
end

Rules.MAX_FRONT = 2
Rules.MAX_BACK = 3

function Rules.playerLevel(xp: number): number
	return math.floor(xp / Config.PlayerXpPerLevel) + 1
end

-- Cost to go from hero.level to hero.level + 1, or nil at max level.
function Rules.levelCost(hero: HeroSave): (number?, number)
	if hero.level >= Config.MaxLevel then
		return nil, 0
	end
	return Config.levelGoldCost(hero.level), Config.CoreLevels[hero.level] or 0
end

-- Duplicates needed for the next star, or nil at max stars.
function Rules.starCost(hero: HeroSave): number?
	if hero.stars >= Config.MaxStars then
		return nil
	end
	return Config.DuplicatesPerStar * hero.stars
end

function Rules.refund(hero: HeroSave): (number, number)
	return math.floor(hero.goldSpent * Config.LevelRefundRatio), math.floor(hero.coresSpent * Config.LevelRefundRatio)
end

function Rules.multiplier(hero: HeroSave): number
	return Config.statMultiplier(hero.level, hero.stars)
end

-- How strong each level 1 hero is in practice, measured by the balance test (6,000 random teams on
-- the late campaign stages); 1 is average. Health and attack alone ranked plain Commons above
-- heroes with strong kits. Re-measure after big changes to the heroes.
local STRENGTH: { [string]: number } = {
	Stoker = 1.35,
	Tracker = 1.31,
	Warden = 1.25,
	Pyre = 1.22,
	Beekeeper = 1.16,
	Riftwalker = 1.03,
	FrostKnight = 1.04,
	Lamplighter = 1.02,
	IceFisher = 1.02,
	Sniper = 1.02,
	Duelist = 1.01,
	Bellringer = 1,
	Acrobat = 1,
	Alchemist = 0.98,
	Timekeeper = 0.98,
	Conductor = 0.96,
	StormCaller = 0.96,
	Guard = 0.95,
	Lancer = 0.95,
	Falconer = 0.92,
	Brawler = 0.92,
	Puppeteer = 0.91,
	Mason = 0.9,
	Drummer = 0.9,
	Skater = 0.86,
	Baker = 0.86,
	Brewer = 0.86,
	Herbalist = 0.82,
}

-- A rough single number for sorting heroes and auto-fill.
function Rules.power(heroId: string, hero: HeroSave): number
	return math.floor(500 * (STRENGTH[heroId] or 1) * Rules.multiplier(hero))
end

function Rules.teamSize(team: Layout): number
	return #team.Front + #team.Back
end

-- True for a plain list: keys 1 to #row and nothing else. `#row` skips text keys and can miscount
-- gaps, so without this a hacked client could send more heroes than the row limits allow.
local function isList(row: { [any]: any }): boolean
	local count = 0
	for _ in row do
		count += 1
	end
	if count ~= #row then
		return false
	end
	for i = 1, count do
		if row[i] == nil then
			return false
		end
	end
	return true
end

-- A team is valid if every hero is owned, used once, rows are within limits, and it fits the unlocked slots.
function Rules.validTeam(team: any, owned: { [string]: HeroSave }, slots: number): boolean
	if typeof(team) ~= "table" or typeof(team.Front) ~= "table" or typeof(team.Back) ~= "table" then
		return false
	end
	if not isList(team.Front) or not isList(team.Back) then
		return false
	end
	if #team.Front > Rules.MAX_FRONT or #team.Back > Rules.MAX_BACK then
		return false
	end
	local count = #team.Front + #team.Back
	if count < 1 or count > slots then
		return false
	end
	local seen = {}
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if typeof(id) ~= "string" or not owned[id] or seen[id] then
				return false
			end
			seen[id] = true
		end
	end
	return true
end

-- Auto-fill (D-064/D-065, campaign only): strongest heroes, each in its suggested row when there is room.
function Rules.autoFill(owned: { [string]: HeroSave }, slots: number): Layout
	local list = {}
	for id, hero in owned do
		table.insert(list, { id = id, power = Rules.power(id, hero) })
	end
	table.sort(list, function(a, b)
		if a.power ~= b.power then
			return a.power > b.power
		end
		return a.id < b.id
	end)
	local team: Layout = { Front = {}, Back = {} }
	for _, entry in list do
		if Rules.teamSize(team) >= slots then
			break
		end
		local preferred = HeroData[entry.id].row
		local frontFull = #team.Front >= Rules.MAX_FRONT
		local backFull = #team.Back >= Rules.MAX_BACK
		if preferred == "Front" and not frontFull or backFull then
			table.insert(team.Front, entry.id)
		else
			table.insert(team.Back, entry.id)
		end
	end
	-- Someone has to stand in front.
	if #team.Front == 0 and #team.Back > 0 then
		table.insert(team.Front, table.remove(team.Back, 1) :: string)
	end
	return team
end

return Rules
