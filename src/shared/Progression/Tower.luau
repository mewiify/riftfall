--!strict
-- The Tower: an endless climb with the same floors for everyone (D-047).
-- Heroes start every floor at full health and can be used on every floor. Each floor pays once.
-- All numbers are placeholders to tune in playtests.

local Tower = {}

Tower.UNLOCK_STAGE = 5 -- campaign stage to clear first
Tower.RULE_EVERY = 5 -- these floors add a rule
Tower.BOSS_EVERY = 10 -- these floors also have a boss

export type Layout = { Front: { string }, Back: { string } }
export type Rewards = { gold: number, gems: number, xp: number, cores: number }
export type Rule = { id: string, name: string, text: string }
export type Floor = {
	name: string,
	enemies: Layout,
	scale: number,
	hpScale: number,
	rule: Rule?,
	boss: boolean,
	rewards: Rewards,
}

-- The battle engine applies these by id (BattleEngine.applyRule).
Tower.RULES = {
	{ id = "Shielded", name = "Shielded", text = "Enemies start with a 25% Shield." },
	{ id = "Chilled", name = "Cold start", text = "Your heroes start with Chill." },
	{ id = "HalfHealing", name = "Weak healing", text = "All healing is halved." },
	{ id = "Rallied", name = "Fired up", text = "Enemies start with Rally." },
	{ id = "Swift", name = "Swift", text = "Enemies are 20% faster." },
} :: { Rule }

local GROUPS: { Layout } = {
	{ Front = { "Grunt", "Grunt" }, Back = { "Slinger" } },
	{ Front = { "Brute" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Grunt", "Brute" }, Back = { "Slinger" } },
	{ Front = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Brute", "Brute" }, Back = { "Slinger" } },
	{ Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Grunt", "Grunt" }, Back = { "Slinger", "Slinger", "Slinger" } },
}
-- From floor 11 the chapter 2 enemies join in, mixed with a few familiar groups.
local LATE_FROM = 11
local LATE_GROUPS: { Layout } = {
	{ Front = { "Brute", "Grunt" }, Back = { "Slinger", "Mender" } },
	{ Front = { "Shieldbearer", "Brute" }, Back = { "Slinger" } },
	{ Front = { "Grunt", "Grunt" }, Back = { "Spitter", "Slinger" } },
	{ Front = { "Brute", "Brute" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Lurker", "Brute" }, Back = { "Slinger" } },
	{ Front = { "Shieldbearer", "Grunt" }, Back = { "Spitter", "Mender" } },
	{ Front = { "Lurker", "Lurker" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Shieldbearer", "Brute" }, Back = { "Spitter", "Spitter", "Mender" } },
	{ Front = { "Brute", "Grunt" }, Back = { "Slinger", "Slinger", "Slinger" } },
	{ Front = { "Lurker", "Shieldbearer" }, Back = { "Spitter", "Slinger", "Mender" } },
	{ Front = { "Brute", "Brute" }, Back = { "Spitter", "Slinger" } },
}
local BOSS_GROUPS: { Layout } = {
	{ Front = { "Boss" }, Back = { "Slinger", "Slinger" } },
	{ Front = { "Boss", "Grunt" }, Back = { "Slinger" } },
	{ Front = { "Boss", "Shieldbearer" }, Back = { "Slinger" } },
	{ Front = { "Boss" }, Back = { "Spitter", "Mender" } },
	{ Front = { "Boss", "Lurker" }, Back = { "Slinger" } },
}

local FIRST_SCALE = 1.1
local SCALE_PER_FLOOR = 0.06
local BOSS_SCALE = 0.55 -- the boss is already much tougher than other enemies

local function groupFor(n: number): Layout
	if n % Tower.BOSS_EVERY == 0 then
		return BOSS_GROUPS[(n // Tower.BOSS_EVERY - 1) % #BOSS_GROUPS + 1]
	elseif n >= LATE_FROM then
		return LATE_GROUPS[(n - LATE_FROM) % #LATE_GROUPS + 1]
	end
	return GROUPS[(n - 1) % #GROUPS + 1]
end

function Tower.floor(n: number): Floor
	local boss = n % Tower.BOSS_EVERY == 0
	local hasRule = n % Tower.RULE_EVERY == 0
	local scale = FIRST_SCALE + SCALE_PER_FLOOR * (n - 1)
	if boss then
		scale *= BOSS_SCALE
	end
	return {
		name = "Floor " .. n,
		enemies = groupFor(n),
		scale = scale,
		hpScale = scale,
		rule = if hasRule then Tower.RULES[(n // Tower.RULE_EVERY - 1) % #Tower.RULES + 1] else nil,
		boss = boss,
		rewards = {
			gold = 150 + 20 * n,
			gems = if boss then 300 elseif hasRule then 150 else 0,
			xp = 0,
			cores = if boss then 3 elseif hasRule then 1 else 0,
		},
	}
end

-- stage = the highest open campaign stage
function Tower.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > Tower.UNLOCK_STAGE
end

return Tower
