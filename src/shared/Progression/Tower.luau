--!strict
-- The Tower: an endless climb with the same floors for everyone (D-047).
-- Heroes start every floor at full health and can be used on every floor.
-- Seasons (Earl, 2026-12-18): the Tower uses the Duo Tower's 4-week season calendar. Each season everyone
-- climbs from floor 1 again, and every floor pays its gems again on its first clear that season.
-- All numbers are placeholders to tune in playtests.

local HeroData = require(script.Parent.Parent.Combat.HeroData)
local Rules = require(script.Parent.Rules)

local Tower = {}

Tower.UNLOCK_STAGE = 5 -- campaign stage to clear first
Tower.RULE_EVERY = 5 -- these floors add a rule
Tower.BOSS_EVERY = 10 -- these floors also have a boss
Tower.TWO_RULES_FROM = 60 -- boss floors from here on have two rules
Tower.SEALED_SLOTS = 4 -- heroes allowed on a "Sealed slot" floor
Tower.SEALED_FROM = 50 -- "Sealed slot" never shows up before this floor
Tower.HUMBLE_RARITIES = { Common = true, Rare = true } :: { [string]: boolean }

export type Layout = { Front: { string }, Back: { string } }
export type Rewards = { gold: number, gems: number, xp: number, cores: number }
export type Rule = { id: string, name: string, text: string, hint: string? } -- hint: what counters the rule
export type Floor = {
	name: string,
	enemies: Layout,
	scale: number,
	hpScale: number,
	rules: { Rule }, -- none, one, or two on late boss floors
	boss: boolean,
	rewards: Rewards,
}

-- The battle engine applies these by id (BattleEngine.applyRules), except Humble and Sealed, which
-- limit the team instead (Tower.teamProblem). Rule floors go through this list in order, then start
-- over: floor 5 is the first one, floor 30 is Thorns and floor 90 is Sealed slot.
Tower.RULES = {
	{ id = "Shielded", name = "Shielded", text = "Enemies start with a 25% Shield.", hint = "Big hits and many quick hits break Shields fast." },
	{ id = "Chilled", name = "Cold start", text = "Your heroes start with Chill.", hint = "Your heroes start slow. A healer or Shield helps you through the first turns." },
	{ id = "HalfHealing", name = "Weak healing", text = "All healing is halved.", hint = "Healing is weak here. Shields and fast damage work better." },
	{ id = "Rallied", name = "Fired up", text = "Enemies start with Rally.", hint = "Enemies hit hard from the start. Shield your front row." },
	{ id = "Swift", name = "Swift", text = "Enemies are 20% faster.", hint = "Enemies act first. Shields and tough front-liners help." },
	{ id = "Thorns", name = "Thorns", text = "Enemies deal 20% of hit damage back to the attacker.", hint = "Many small hits hurt you back. Use fewer, bigger hits, or Burn and Poison." },
	{ id = "Enrage", name = "Enrage", text = "Enemies below half health deal 50% more damage.", hint = "Finish hurt enemies quickly. Big hits and Mark work well." },
	{ id = "RiftSurge", name = "Rift Surge", text = "Every effect lasts 1 turn longer, for both sides.", hint = "Effects last longer. Burn, Poison and Shield teams shine." },
	{ id = "LastStand", name = "Last Stand", text = "The last enemy standing has double attack.", hint = "Hits on all enemies help the last one fall before it gets strong." },
	{ id = "Regrowth", name = "Regrowth", text = "Enemies start with Regen.", hint = "Enemies heal every turn. Out-damage it with big hits or Poison." },
	{ id = "GuardedBack", name = "Guarded back row", text = "The enemy back row starts with a 50% Shield.", hint = "The back row is Shielded. Clear the front first, or break Shields with big hits." },
	{ id = "Flipped", name = "Flipped", text = "Enemies attack your back row first.", hint = "Your back row gets hit first. Put tough heroes or Shields there." },
	{ id = "Cooldowns", name = "Locked abilities", text = "Your heroes' abilities start on cooldown.", hint = "Abilities start locked. Heroes with strong passives shine." },
	{ id = "Exposed", name = "Exposed", text = "Your back row starts Marked.", hint = "Your back row takes extra damage. Shield it or put tough heroes there." },
	{ id = "Humble", name = "Humble floor", text = "Only Common and Rare heroes can fight.", hint = "Only Commons and Rares. Build a team of them before you climb." },
	{ id = "ShortFuse", name = "Short fuse", text = "Win within 20 rounds or you lose.", hint = "Only 20 rounds. Bring your hardest hitters." },
	{ id = "Proof", name = "Proof", text = "Enemies ignore one effect." }, -- shown as one of PROOFS
	{ id = "Sealed", name = "Sealed slot", text = "Only 4 heroes can fight.", hint = "Only 4 heroes. Pick your strongest four." },
} :: { Rule }

-- "Proof" takes the next one of these each time it shows up.
local PROOFS = {
	{ id = "BurnProof", name = "Burn-proof", text = "Enemies cannot be given Burn.", hint = "Burn won't work here. Try a Poison or Chill team." },
	{ id = "PoisonProof", name = "Poison-proof", text = "Enemies cannot be given Poison.", hint = "Poison won't work here. Try a Burn or Chill team." },
	{ id = "ChillProof", name = "Chill-proof", text = "Enemies cannot be given Chill.", hint = "Chill won't work here. Try a Burn or Poison team." },
} :: { Rule }

-- Rules that never share a floor: they cancel out, do the same job, or pile up too hard.
local CONFLICTS = {
	{ "Humble", "Sealed" },
	{ "HalfHealing", "Regrowth" },
	{ "Shielded", "GuardedBack" },
	{ "Enrage", "LastStand" },
	{ "Flipped", "Exposed" },
}

local function conflict(a: string, b: string): boolean
	for _, pair in CONFLICTS do
		if (pair[1] == a and pair[2] == b) or (pair[1] == b and pair[2] == a) then
			return true
		end
	end
	return false
end
Tower.conflict = conflict -- do these two rules never share a floor? (event towers use it too)

-- A floor rule by id, from RULES or the Proof rules (BurnProof, PoisonProof, ChillProof), or nil.
-- "Proof" itself is not a rule a floor can use directly.
function Tower.ruleById(id: string): Rule?
	for _, list in { Tower.RULES, PROOFS } do
		for _, rule in list do
			if rule.id == id and id ~= "Proof" then
				return rule
			end
		end
	end
	return nil
end

-- Which entries of Tower.RULES the k-th rule floor uses.
local function rulePicks(k: number): (number, number?)
	local count = #Tower.RULES
	local n = k * Tower.RULE_EVERY
	local first = (k - 1) % count + 1
	if n < Tower.TWO_RULES_FROM or n % Tower.BOSS_EVERY ~= 0 then
		return first, nil
	end
	-- The second rule walks through the same list, one step per boss floor. It skips rules players
	-- have not met yet, and the rules of the rule floors right before and after this one.
	local start = (n - Tower.TWO_RULES_FROM) // Tower.BOSS_EVERY
	for step = 0, count - 1 do
		local second = (start + step) % count + 1
		local near = second == first or second == (k - 2) % count + 1 or second == k % count + 1
		local id = Tower.RULES[second].id
		local tooEarly = second > k or (id == "Sealed" and n < Tower.SEALED_FROM)
		if not near and not tooEarly and not conflict(Tower.RULES[first].id, id) then
			return first, second
		end
	end
	return first, nil
end

local function rulesFor(n: number): { Rule }
	if n % Tower.RULE_EVERY ~= 0 then
		return {}
	end
	local k = n // Tower.RULE_EVERY
	local first, second = rulePicks(k)
	local rules = { Tower.RULES[first] }
	if second then
		table.insert(rules, Tower.RULES[second])
	end
	for i, rule in rules do
		if rule.id == "Proof" then
			local seen = 0
			for earlier = 1, k - 1 do
				local a, b = rulePicks(earlier)
				if Tower.RULES[a].id == "Proof" or (b and Tower.RULES[b].id == "Proof") then
					seen += 1
				end
			end
			rules[i] = PROOFS[seen % #PROOFS + 1]
		end
	end
	return rules
end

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
-- Extra strength for single floors (Earl chose the "middle ground", then also floors 31-35, 2026-12-16).
-- Without it, players who beat floor 30 walk straight on to floor 40.
local FLOOR_SCALE: { [number]: number } = { [31] = 1.1, [32] = 1.12, [33] = 1.28, [34] = 1.36, [35] = 1.38 }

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
	local rules = rulesFor(n)
	local hasRule = #rules > 0
	local scale = (FIRST_SCALE + SCALE_PER_FLOOR * (n - 1)) * (FLOOR_SCALE[n] or 1)
	if boss then
		scale *= BOSS_SCALE
	end
	return {
		name = "Floor " .. n,
		enemies = groupFor(n),
		scale = scale,
		hpScale = scale,
		rules = rules,
		boss = boss,
		rewards = {
			gold = 150 + 20 * n,
			gems = if boss then 400 elseif hasRule then 300 else 120, -- paid again on the first clear each season
			xp = 0,
			cores = if boss then 3 elseif hasRule then 1 else 0,
		},
	}
end

-- One line on what counters this floor's rules, shown in the enemy preview (Earl, 2026-12-18), or nil.
-- Two-rule floors show only the first rule's tip, so the box stays readable on phones.
function Tower.hint(floor: Floor): string?
	local first = floor.rules[1]
	return if first then first.hint else nil
end

local function hasRuleId(floor: Floor, id: string): boolean
	for _, rule in floor.rules do
		if rule.id == id then
			return true
		end
	end
	return false
end

local function heroAllowed(floor: Floor, heroId: string): boolean
	return not hasRuleId(floor, "Humble") or Tower.HUMBLE_RARITIES[HeroData[heroId].rarity] == true
end

local HUMBLE_TEXT = "Only Common and Rare heroes can fight on this floor."
local SEALED_TEXT = string.format("Only %d heroes can fight on this floor.", Tower.SEALED_SLOTS)

-- Why this team cannot start the floor, or nil if it can.
function Tower.teamProblem(floor: Floor, team: Layout): string?
	if #team.Front + #team.Back == 0 then
		return "Add heroes to your team first."
	end
	for _, row in { team.Front, team.Back } do
		for _, id in row do
			if not heroAllowed(floor, id) then
				return HUMBLE_TEXT
			end
		end
	end
	if hasRuleId(floor, "Sealed") and #team.Front + #team.Back > Tower.SEALED_SLOTS then
		return SEALED_TEXT
	end
	return nil
end

-- Auto-fill for a floor: the strongest team its rules let in (Humble, Sealed). Works for every mode whose
-- fights carry Tower rules. An empty team means none of the player's heroes may fight here.
function Tower.autoFill(floor: Floor, owned: { [string]: any }, slots: number): Layout
	local allowed = {}
	for id, hero in owned do
		if HeroData[id] and heroAllowed(floor, id) then
			allowed[id] = hero
		end
	end
	return Rules.autoFill(allowed, if hasRuleId(floor, "Sealed") then math.min(slots, Tower.SEALED_SLOTS) else slots)
end

-- Why this change to the saved team is refused, or nil. Only adding a hero can be refused, so a team
-- that breaks the rule can still be fixed one hero at a time.
function Tower.saveProblem(floor: Floor, before: Layout, after: Layout): string?
	for _, row in { after.Front, after.Back } do
		for _, id in row do
			if not table.find(before.Front, id) and not table.find(before.Back, id) then
				if not heroAllowed(floor, id) then
					return HUMBLE_TEXT
				elseif hasRuleId(floor, "Sealed") and #after.Front + #after.Back > Tower.SEALED_SLOTS then
					return SEALED_TEXT
				end
			end
		end
	end
	return nil
end

-- stage = the highest open campaign stage
function Tower.unlocked(stage: number, campaignDone: boolean): boolean
	return campaignDone or stage > Tower.UNLOCK_STAGE
end

return Tower
