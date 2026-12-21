--!strict
-- The heroes built so far (working labels, placeholder stats). Full list: Roster Plan in the vault.
-- Each hero: stats, one passive, 0-3 abilities, a suggested row with a personal row buff (D-027, D-061).

local Effects = require(script.Parent.Effects)
local BURN = string.format("%.0f%%", Effects.BURN_RATIO * 100)

export type Ability = {
	id: string,
	name: string,
	cooldown: number, -- counted in the hero's own turns
	text: string,
	value: number?, -- the ability's main number; {v} in the text shows it as a percentage
	bonus: number?, -- a second number; {w} in the text shows it as a percentage
}

-- Extra line on a passive that cares about turn order this round (D-116).
-- "damage": more damage if I act before my target. "mark": my target counts as Marked if I act first.
export type Ambush = { kind: string, value: number? }

-- Example: { on = "kill", give = "Heal", to = "weakest", value = 0.1, perStar = { value = 0.02 } }
-- A trigger without its own value or turns uses the passive's, so {v} in the text can show it.
export type Trigger = {
	on: string,
	give: string,
	to: string,
	who: string?, -- "me" (default) or "team"
	value: number?, -- a share: of the target's max health (Heal, Shield) or of my attack (Damage)
	turns: number?,
	effect: string?, -- effectApplied: only this effect
	below: number?, -- lowHealth: the share of max health to drop below
	every: number?, -- turnStart: only every this many turns
	limit: string?, -- "battle" or "round": at most once in each
	perStar: { [string]: number }?,
}

export type UnitDef = {
	id: string,
	name: string,
	rarity: string,
	class: string?, -- "DPS", "Tank", "Support" or "Healer"; set from CLASSES below, enemies have none
	hp: number,
	atk: number,
	spd: number,
	row: string, -- suggested row: "Front" or "Back"
	rowBuff: { [string]: { hp: number?, atk: number? } },
	rowBuffText: string,
	passive: {
		id: string, text: string, value: number?, team: number?, turns: number?, ambush: Ambush?, cap: number?,
		triggers: { Trigger }?,
		perStar: { [string]: number }?,
	},
	abilities: { Ability },
	color: Color3,
	event: boolean?, -- limited event hero: only from its event banner, never from normal summons
}

-- Fills {v} in from the value next to it, so the text can never disagree with the rules.
local function fill(entry: any)
	if entry.value then
		entry.text = string.gsub(entry.text, "{v}", tostring(math.floor(entry.value * 100 + 0.5)))
	end
	if entry.bonus then
		entry.text = string.gsub(entry.text, "{w}", tostring(math.floor(entry.bonus * 100 + 0.5)))
	end
	if entry.cap then
		entry.text = string.gsub(entry.text, "{cap}", tostring(entry.cap))
	end
	if entry.team then -- a second number, for most passives what the whole team gets while this hero stands
		entry.text = string.gsub(entry.text, "{t}", tostring(math.floor(entry.team * 100 + 0.5)))
	end
	if entry.ambush and entry.ambush.value then
		entry.text = string.gsub(entry.text, "{a}", tostring(math.floor(entry.ambush.value * 100 + 0.5)))
	end
	for i, t in entry.triggers or {} do -- {1} is the first trigger's own value
		if t.value then
			entry.text = string.gsub(entry.text, "{" .. i .. "}", tostring(math.floor(t.value * 100 + 0.5)))
		end
	end
end

local ROW_BUFFS: { [string]: any } = {
	Front = { buff = { Front = { hp = 0.2 } }, text = "Front row: +20% health" },
	Back = { buff = { Back = { atk = 0.15 } }, text = "Back row: +15% attack" },
	Either = { -- flex heroes (D-023)
		buff = { Front = { hp = 0.2 }, Back = { atk = 0.15 } },
		text = "Back row: +15% attack. Front row: +20% health.",
	},
}

-- Short form for the heroes added in D-096.
local function hero(
	id: string,
	rarity: string,
	row: string,
	hp: number,
	atk: number,
	spd: number,
	rgb: { number },
	passive: any,
	abilities: { any },
	name: string?
): UnitDef
	return {
		id = id,
		name = name or id,
		rarity = rarity,
		hp = hp,
		atk = atk,
		spd = spd,
		row = if row == "Either" then "Front" else row,
		rowBuff = ROW_BUFFS[row].buff,
		rowBuffText = ROW_BUFFS[row].text,
		passive = passive,
		abilities = abilities,
		color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
	}
end

local HeroData: { [string]: UnitDef } = {
	Herbalist = {
		id = "Herbalist",
		name = "Herbalist",
		rarity = "Common",
		hp = 1130,
		atk = 148,
		spd = 106,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "RegenOnAttack", value = 0.11, text = "My attacks also give the weakest ally Regen. My team deals {v}% more damage to Poisoned enemies." },
		abilities = {},
		color = Color3.fromRGB(110, 190, 110),
	},
	Guard = {
		id = "Guard",
		name = "Guard",
		rarity = "Common",
		hp = 890,
		atk = 78,
		spd = 95,
		row = "Front",
		rowBuff = { Front = { hp = 0.2 } },
		rowBuffText = "Front row: +20% health",
		passive = { id = "DamageReduction", text = "Takes 9% less damage." },
		abilities = {
			{ id = "Protect", name = "Protect", cooldown = 2, text = "Give the weakest ally a 17% Shield." },
		},
		color = Color3.fromRGB(120, 150, 190),
	},
	Stoker = {
		id = "Stoker",
		name = "Stoker",
		rarity = "Common",
		hp = 850,
		atk = 118,
		spd = 92,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "BurnAndDouble", text = `My attacks Burn the target for {Effects.BURN_TICKS} turns, {BURN} of my attack each turn. I deal double damage to enemies another ally Burned.` },
		abilities = {},
		color = Color3.fromRGB(200, 70, 50),
	},
	Tracker = {
		id = "Tracker",
		name = "Tracker",
		rarity = "Rare",
		hp = 780,
		atk = 91,
		spd = 106,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 } },
		rowBuffText = "Back row: +15% attack",
		passive = { id = "PoisonAndMark", text = "My hits Poison the target. My attacks also Mark it." },
		abilities = {
			{ id = "Volley", name = "Volley", cooldown = 3, value = 0.43, text = "Hit every enemy for {v}% of my attack." },
		},
		color = Color3.fromRGB(90, 170, 90),
	},
	Warden = {
		id = "Warden",
		name = "Warden",
		rarity = "Epic",
		hp = 810,
		atk = 55,
		spd = 90,
		row = "Front",
		rowBuff = { Front = { hp = 0.2 } },
		rowBuffText = "Front row: +20% health",
		passive = { id = "FrontShieldAtStart", text = "At the start of the battle, give the front row a 20% Shield." },
		abilities = {
			{ id = "Taunt", name = "Taunt", cooldown = 3, text = "Draw enemy attacks for 2 turns." },
			{
				id = "Bulwark",
				name = "Bulwark",
				cooldown = 2,
				text = "Apply a 38% Shield to himself until it breaks. Cannot be used while he already has a Shield.",
			},
		},
		color = Color3.fromRGB(80, 120, 220),
	},
	Pyre = {
		id = "Pyre",
		name = "Pyre",
		rarity = "Legendary",
		hp = 800,
		atk = 93,
		spd = 115,
		row = "Back",
		rowBuff = { Back = { atk = 0.15 }, Front = { hp = 0.2 } },
		rowBuffText = "Back row: +15% attack. Front row: +20% health.",
		passive = { id = "LongBurnOnAttack", team = 0.17, text = `My attacks Burn the target for {Effects.PYRE_ATTACK_BURN_TICKS} turns, {BURN} of my attack each turn. My team's Burns deal \{t}% more damage.` },
		abilities = {
			{ id = "Flare", name = "Flare", cooldown = 3, text = `Burn every enemy for {Effects.FLARE_BURN_TICKS} turns, {BURN} of my attack each turn.` },
			{
				id = "Detonate",
				name = "Detonate",
				cooldown = 4,
				value = 0.49,
				text = "End all Burn on the enemy with the most and deal its remaining damage at once, at least {v}% of my attack.",
			},
		},
		color = Color3.fromRGB(255, 170, 40),
	},

	-- Common ------------------------------------------------------------------
	Brewer = hero("Brewer", "Common", "Back", 820, 160, 112, { 200, 150, 220 }, {
		id = "RallyOnAttack", text = "My attacks also give the DPS ally with the highest attack Rally.",
	}, {}),
	Skater = hero("Skater", "Common", "Back", 920, 202, 118, { 150, 215, 245 }, {
		id = "ChillOnAttack", value = 0.08, text = "My attacks Chill the target and give the slowest other ally {v}% more speed for 2 turns.",
	}, {}),
	Drummer = hero("Drummer", "Common", "Back", 700, 190, 110, { 225, 120, 90 }, {
		id = "RallyFrontAtStart", turns = 4, text = "At the start of the battle, give the front row Rally for 4 turns.",
	}, {}),
	Falconer = hero("Falconer", "Common", "Back", 820, 113, 107, { 160, 125, 85 }, {
		id = "MarkAndHunt",
		value = 0.44,
		ambush = { kind = "mark" },
		text = "My attacks Mark the target. I deal {v}% more damage to Marked enemies. If I act before my target this round, it counts as Marked for my hit.",
	}, {}),
	Mason = hero("Mason", "Common", "Front", 890, 126, 88, { 175, 165, 150 }, {
		id = "StrongWhileShielded", value = 0.23, team = 0.04, text = "While I have a Shield, I deal {v}% more damage and my attacks give the weakest ally a {t}% Shield.",
	}, {}),
	Brawler = hero("Brawler", "Common", "Front", 940, 81, 98, { 205, 95, 75 }, {
		id = "StrongWhileHurt", value = 0.61, text = "The more health I have lost, the more damage I deal, up to {v}% more.",
	}, {}),

	-- Rare --------------------------------------------------------------------
	Acrobat = hero("Acrobat", "Rare", "Front", 630, 111, 129, { 235, 110, 170 }, {
		id = "JumpToBack",
		ambush = { kind = "damage", value = 0.36 },
		triggers = { { on = "battleStart", give = "Haste", to = "team", value = 0.46, turns = 3 } },
		text = "My attacks skip the front row and hit the back row. If I act before my target this round, I deal {a}% more damage. After the first round, my team is {1}% faster for 2 turns.",
	}, {
		{ id = "RibbonDance", name = "Ribbon Dance", cooldown = 2, value = 1.9, text = "Hit the enemy with the least health for {v}% of my attack." },
	}),
	Beekeeper = hero("Beekeeper", "Rare", "Back", 600, 114, 108, { 235, 195, 70 }, {
		id = "PoisonHeals", value = 0.18, text = "When Poison hurts an enemy on its turn, the ally with the least health heals {v}% of that damage.",
	}, {
		{ id = "Swarm", name = "Swarm", cooldown = 2, value = 0.42, text = "Hit every enemy for {v}% of my attack and Poison them." },
	}),
	IceFisher = hero("IceFisher", "Rare", "Back", 610, 115, 94, { 110, 160, 200 }, {
		id = "MarkAfterChill", text = "My hits Chill the target. When Chill runs out on an enemy, it is Marked.",
	}, {
		{ id = "IceHook", name = "Ice Hook", cooldown = 2, value = 2.68, text = "Hit an enemy for {v}% of my attack and Chill it." },
	}, "Ice Fisher"),
	Baker = hero("Baker", "Rare", "Back", 900, 118, 96, { 240, 205, 150 }, {
		id = "RegenTeamAtStart", turns = 3, text = "At the start of the battle, give the whole team Regen for 3 turns. When an ally's Regen runs out, they get Rally for that turn.",
	}, {
		{ id = "FreshBread", name = "Fresh Bread", cooldown = 3, value = 0.1, text = "Heal the whole team for {v}% of their max health and give them Regen." },
	}),
	Bellringer = hero("Bellringer", "Rare", "Back", 1080, 139, 97, { 215, 175, 95 }, {
		id = "CleanseOnTurn", text = "At the start of my turn, clear every debuff from one ally and give them Rally for 1 turn.",
	}, {
		{ id = "GreatBell", name = "Great Bell", cooldown = 2, value = 0.46, text = "Clear every debuff from the team and hit every enemy for {v}% of my attack." },
	}),
	Lancer = hero("Lancer", "Rare", "Front", 820, 89, 96, { 140, 150, 215 }, {
		id = "Pierce", value = 0.17, team = 0.1,
		text = "My attacks also hit an enemy in the back row for {v}% of my attack. I deal {t}% more damage to enemies with a debuff.",
	}, {
		{ id = "Charge", name = "Charge", cooldown = 3, value = 0.89, text = "Hit every front-row enemy for {v}% of my attack. With no front row, hit one enemy." },
	}),

	-- Epic --------------------------------------------------------------------
	StormCaller = hero("StormCaller", "Epic", "Back", 730, 106, 107, { 130, 120, 245 }, {
		id = "ChainLightning", value = 0.19, team = 0.07,
		text = "After I attack, lightning hits every other enemy that has a debuff for {v}% of my attack, plus {t}% for each debuff on it.",
	}, {
		{ id = "StaticField", name = "Static Field", cooldown = 4, value = 0.57, text = "Hit every enemy for {v}% of my attack and Mark them." },
		{ id = "Thunderclap", name = "Thunderclap", cooldown = 3, value = 0.36, text = "Hit every enemy for {v}% of my attack. Enemies with a debuff take double." },
	}, "Storm Caller"),
	Duelist = hero("Duelist", "Epic", "Front", 820, 75, 109, { 190, 60, 90 }, {
		id = "StrikeBack", value = 0.2, text = "Once per turn, when an enemy hits a hero in our front row, I strike back for {v}% of my attack.",
	}, {
		{ id = "EnGarde", name = "En Garde", cooldown = 4, text = "Taunt for 2 turns." },
		{ id = "Flurry", name = "Flurry", cooldown = 3, value = 0.4, text = "Hit an enemy 3 times for {v}% of my attack each." },
	}),
	Puppeteer = hero("Puppeteer", "Epic", "Back", 780, 117, 103, { 170, 110, 130 }, {
		id = "CopyEffects", text = "My attacks copy the target's debuffs to another enemy. Each copy I make carries only the newest Burn and the newest Poison.",
	}, {
		{ id = "PullStrings", name = "Pull Strings", cooldown = 3, value = 0.56, text = "Make the enemy with the highest attack hit one of its own allies for {v}% of its attack." },
		{ id = "Tangle", name = "Tangle", cooldown = 5, text = "Copy the debuffs of the enemy with the most onto every other enemy." },
	}),
	Sniper = hero("Sniper", "Epic", "Back", 730, 117, 103, { 120, 140, 110 }, {
		id = "HuntWeakest", text = "I always target the enemy with the least health. My abilities don't use up Marks. Once per round, I act again after defeating a Marked enemy.",
	}, {
		{ id = "LineUp", name = "Line Up", cooldown = 3, value = 1.09, text = "Hit my target for {v}% of my attack and Mark it." },
		{ id = "LongShot", name = "Long Shot", cooldown = 4, value = 1.77, text = "Hit my target for {v}% of my attack." },
	}),
	Lamplighter = hero("Lamplighter", "Epic", "Back", 1230, 107, 95, { 250, 225, 130 }, {
		id = "OverhealToShield", value = 0.09,
		triggers = { { on = "shieldBreak", give = "Burn", to = "target", turns = 2 } },
		text = "Healing past an ally's full health becomes a Shield, up to {v}% of their health. An enemy that breaks a Shield I gave is Burned for 2 turns.",
	}, {
		{ id = "WarmLight", name = "Warm Light", cooldown = 2, value = 0.18, text = "Heal the weakest ally for {v}% of their max health." },
		{ id = "Fireflies", name = "Fireflies", cooldown = 4, value = 0.15, text = "Heal the whole team for {v}% of their max health." },
	}),

	-- Legendary ---------------------------------------------------------------
	Alchemist = hero("Alchemist", "Legendary", "Back", 830, 107, 107, { 120, 200, 60 }, {
		id = "PoisonOnAttack", team = 0.44, value = 0.1,
		text = "My attacks Poison the target. My team's Poisons deal {t}% more damage, and my team deals {v}% more damage to Poisoned enemies.",
	}, {
		{ id = "Catalyst", name = "Catalyst", cooldown = 3, value = 0.34, text = "Deal all the remaining Poison damage on every enemy at once. The team shares healing equal to {v}% of the damage dealt." },
		{ id = "ToxicCloud", name = "Toxic Cloud", cooldown = 3, value = 0.35, text = "Hit every enemy for {v}% of my attack and Poison them." },
	}),
	FrostKnight = hero("FrostKnight", "Legendary", "Either", 920, 77, 100, { 90, 190, 225 }, {
		id = "FrostStance", value = 0.44, team = 0.17, text = "My team deals {t}% more damage to Chilled enemies. Front row: I deal {v}% more to them. Back row: my attacks Chill every enemy.",
	}, {
		{ id = "GlacierCut", name = "Glacier Cut", cooldown = 3, value = 0.85, text = "Hit an enemy for {v}% of my attack and Chill it." },
		{ id = "IceArmor", name = "Ice Armor", cooldown = 5, value = 0.24, text = "Give myself a {v}% Shield. Cannot be used while I already have a Shield." },
	}, "Frost Knight"),
	Conductor = hero("Conductor", "Legendary", "Back", 600, 111, 119, { 245, 205, 235 }, {
		id = "RallyTeamAtStart", turns = 2, team = 0.07, text = "At the start of the battle, give the whole team Rally for 2 turns. Rally gives my team {t}% more damage on top.",
	}, {
		{ id = "Crescendo", name = "Crescendo", cooldown = 5, text = "Give the whole team Rally." },
		{ id = "Encore", name = "Encore", cooldown = 3, text = "Repeat the last ability another ally used, with my own stats." },
	}),

	-- Mythic ------------------------------------------------------------------
	Riftwalker = hero("Riftwalker", "Mythic", "Either", 900, 190, 100, { 180, 70, 235 }, {
		id = "RiftPower", value = 0.2, cap = 12, text = "I deal {v}% more damage for every debuff across the whole enemy team, up to {cap} debuffs.",
	}, {
		{ id = "Unravel", name = "Unravel", cooldown = 4, value = 0.26, text = "Hit an enemy for {v}% of my attack, then Burn, Poison and Chill it." },
		{ id = "RiftTear", name = "Rift Tear", cooldown = 3, value = 0.64, text = "Hit every enemy for {v}% of my attack. Every enemy with no debuff gets a copy of one debuff from the enemy with the most debuffs." },
		{ id = "VoidStep", name = "Void Step", cooldown = 3, value = 0.85, bonus = 0.48, text = "Hit the enemy with the most debuffs for {v}% of my attack, plus {w}% more for each debuff on it (up to 3), then remove those debuffs." },
	}),
	Timekeeper = hero("Timekeeper", "Mythic", "Back", 780, 132, 114, { 225, 215, 185 }, {
		id = "UndoDefeat", value = 0.59, turns = 2,
		triggers = { { on = "battleStart", give = "Shield", to = "team", value = 0.33 } },
		text = "At the start of the battle, give the whole team a {1}% Shield. If my team has a hero of every rarity, time loops: my whole team acts twice in every 2nd round. Once per battle, when another ally would fall, they stay in the fight with {v}% of their health.",
	}, {
		{ id = "FastForward", name = "Fast Forward", cooldown = 4, text = "The DPS ally with the highest attack takes a turn right after mine." },
		{ id = "Rewind", name = "Rewind", cooldown = 4, text = "Reset the cooldowns of every other ally." },
		{ id = "SlowTime", name = "Slow Time", cooldown = 3, value = 0.57, text = "Hit every enemy for {v}% of my attack and Chill them." },
	}),

	-- Event --------------------------------------------------------------------
	-- Limited winter Mythic, only from the Winter Tower banner (event = true, set below).
	SnowglobeKeeper = hero("SnowglobeKeeper", "Mythic", "Back", 970, 150, 123, { 200, 235, 255 }, {
		id = "WinterHush", value = 0.47, text = "Chilled enemies deal {v}% less damage.",
	}, {
		{ id = "Snowglobe", name = "Snowglobe", cooldown = 5, value = 0.28, text = "Globe the ally with the least health for 1 turn. They can't be hit and heal {v}% of their max health." },
		{ id = "FlurryShake", name = "Flurry Shake", cooldown = 3, value = 0.73, text = "Hit every enemy for {v}% of my attack and Chill them." },
		{ id = "SnowDome", name = "Snow Dome", cooldown = 4, value = 0.23, text = "Give every ally a {v}% Shield." },
	}, "Snowglobe Keeper"),
}
HeroData.SnowglobeKeeper.event = true

for _, def in HeroData do
	fill(def.passive)
	for _, ability in def.abilities do
		fill(ability)
	end
end

-- What each hero is for. Shown as a tag, and auto-fill builds a team from these.
local CLASSES: { [string]: { string } } = {
	Tank = { "Guard", "Warden", "Mason", "Brawler", "Duelist", "FrostKnight" },
	DPS = {
		"Stoker", "Tracker", "Pyre", "Skater", "Falconer", "Acrobat", "Beekeeper", "Lancer",
		"StormCaller", "Sniper", "Alchemist", "Riftwalker",
	},
	Support = { "Brewer", "Drummer", "IceFisher", "Bellringer", "Puppeteer", "Conductor", "Timekeeper", "SnowglobeKeeper" },
	Healer = { "Herbalist", "Baker", "Lamplighter" },
}
for class, ids in CLASSES do
	for _, id in ids do
		HeroData[id].class = class
	end
end

return HeroData
