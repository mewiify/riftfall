--!strict
-- Practice fights on the Units page (plan task "practice"): the party fights the two training
-- dummies or any campaign stage the player has already cleared (Earl's pick, 2026-12-20), and can
-- restart, swap team or change enemy at any time.
-- Practice never pays. It runs on the player's own screen (TeamBuilder/PracticeFight), sends nothing
-- to the server, and its result holds no rewards. These rules have no Roblox calls, so the tests in
-- tests/practice.luau run them as they are.

local Campaign = require(script.Parent.Campaign)
local Rules = require(script.Parent.Rules)
local Evolution = require(script.Parent.Evolution)
local HeroData = require(script.Parent.Parent.Combat.HeroData)
local BattleEngine = require(script.Parent.Parent.Combat.BattleEngine) :: any

export type Layout = { Front: { string }, Back: { string } }
export type Choice = { id: number, name: string }
export type Outcome = { result: string, text: string }

local Practice = {}

Practice.DUMMIES = 0 -- enemy choice 0 is the two dummies; 1 and up are campaign stages

-- The dummies: the rules only know real enemies, so two Grunts are turned into dummies.
local DUMMY_ID = "TrainingDummy"
Practice.DUMMY_ID = DUMMY_ID
local DUMMY_HEALTH = { Front = 10, Back = 8 } -- times the party's total attack, so a fight lasts a few rounds
local DUMMY_ATTACK = 0.025 -- share of the party's average health, so Shields and healing have a use
local DUMMY_NAMES = { Front = "Front dummy", Back = "Back dummy" }
local LOWEST_HEALTH = 0.25 -- nobody falls against the dummies: health stops here
local NO_PASSIVE = { id = "None", text = "No passive." }
local DUMMY_COLOR = Color3.fromRGB(233, 196, 118)

-- The last campaign stage the player has cleared (0 if none). stage is the next stage to play.
local function cleared(stage: any, campaignDone: any): number
	if campaignDone == true then
		return #Campaign
	end
	if typeof(stage) ~= "number" or stage ~= stage then
		return 0
	end
	return math.clamp(math.floor(stage) - 1, 0, #Campaign)
end

-- What the enemy picker lists: the dummies, then every cleared stage in order.
function Practice.choices(stage: any, campaignDone: any): { Choice }
	local list = { { id = Practice.DUMMIES, name = "Training dummies" } }
	for i = 1, cleared(stage, campaignDone) do
		table.insert(list, { id = i, name = "Stage " .. Campaign[i].name })
	end
	return list
end

-- A picked enemy, checked: anything that is not a cleared stage becomes the dummies.
function Practice.enemy(choice: any, stage: any, campaignDone: any): number
	if typeof(choice) ~= "number" or choice ~= choice or choice % 1 ~= 0 then
		return Practice.DUMMIES
	end
	if choice < 1 or choice > cleared(stage, campaignDone) then
		return Practice.DUMMIES
	end
	return choice
end

-- A copy of the team with only owned heroes, each once, within the row limits and team slots.
function Practice.team(team: any, owned: any, slots: number): Layout
	local out: Layout = { Front = {}, Back = {} }
	if typeof(team) ~= "table" or typeof(owned) ~= "table" then
		return out
	end
	local seen, total = {}, 0
	for _, row in { "Front", "Back" } do
		local list = team[row]
		local limit = if row == "Front" then Rules.MAX_FRONT else Rules.MAX_BACK
		if typeof(list) == "table" then
			for _, id in ipairs(list) do
				if typeof(id) == "string" and HeroData[id] and owned[id] and not seen[id]
					and #(out :: any)[row] < limit and total < slots then
					seen[id] = true
					total += 1
					table.insert((out :: any)[row], id)
				end
			end
		end
	end
	return out
end

local function turnIntoDummies(battle: any)
	local dummies = {}
	local attack, health, pace, heroes = 0, 0, 0, 0
	for _, u in battle.units do
		if u.side == "E" then
			table.insert(dummies, u)
		else
			attack += u.atk
			health += u.maxHp
			pace += u.spd
			heroes += 1
		end
	end
	for _, dummy in dummies do
		local name = DUMMY_NAMES[dummy.row]
		dummy.name = name
		dummy.def = {
			id = DUMMY_ID,
			name = name,
			rarity = "Enemy",
			hp = 1,
			atk = 1,
			spd = 1,
			row = dummy.row,
			rowBuff = {},
			rowBuffText = "",
			passive = NO_PASSIVE,
			abilities = {},
			color = DUMMY_COLOR,
		}
		dummy.maxHp = math.floor(attack * DUMMY_HEALTH[dummy.row])
		dummy.hp = dummy.maxHp
		dummy.atk = math.max(1, math.floor(health / heroes * DUMMY_ATTACK))
		dummy.spd = pace / heroes -- acts mid-round, so "acted first" and "already acted" both come up
	end
end

-- A new practice fight, or nil when the team is empty. Heroes get the same levels, stars and
-- evolutions as in a real fight, and a stage gets its real enemies and strength. Calling it again
-- is the restart: every call is a brand new fight.
function Practice.start(team: any, owned: any, slots: number, choice: any, stage: any, campaignDone: any): any
	local layout = Practice.team(team, owned, slots)
	if #layout.Front + #layout.Back == 0 then
		return nil
	end
	local mult, stars, picked = {}, {}, {}
	for _, row in { layout.Front, layout.Back } do
		for _, id in row do
			local h = owned[id]
			mult[id] = if typeof(h.mult) == "number" then h.mult else Rules.multiplier(h)
			stars[id] = if typeof(h.stars) == "number" then h.stars else 1
			picked[id] = h
		end
	end
	local options = { heroMult = mult, heroStars = stars, heroEvo = Evolution.choices(picked) }
	local index = Practice.enemy(choice, stage, campaignDone)
	if index == Practice.DUMMIES then
		local battle = BattleEngine.new(layout, { Front = { "Grunt" }, Back = { "Grunt" } }, options)
		turnIntoDummies(battle)
		return battle
	end
	local s = Campaign[index]
	options.enemyScale = s.scale
	options.enemyHpScale = s.hpScale
	return BattleEngine.new(layout, s.enemies, options)
end

-- Only the dummies keep heroes standing; a stage is a real fight that can be lost.
function Practice.standsAgainst(choice: number): boolean
	return choice == Practice.DUMMIES
end

-- Against the dummies, heroes never drop below a quarter of their health.
function Practice.keepStanding(battle: any)
	for _, u in battle.units do
		if u.side == "P" then
			u.hp = math.max(u.hp, math.floor(u.maxHp * LOWEST_HEALTH))
		end
	end
end

-- How a stage practice ended, for the note over the fight. Holds no rewards on purpose.
function Practice.outcome(battle: any, choice: number): Outcome?
	local result = battle.result
	if result == nil then
		return nil
	end
	local stage = Campaign[choice]
	local name = if stage then "Stage " .. stage.name else "Practice"
	local text = if result == "win" then name .. " practice won! No rewards in practice."
		else name .. " practice lost. No rewards in practice. Restart to try again."
	return { result = result, text = text }
end

return Practice
