--!strict
-- When Smart Auto uses each ability: one plain condition per ability, kept as data.
--
-- Smart Auto (SmartAuto.luau) scores every move by trying it on a copy of the battle. Moves whose worth
-- doesn't show up as damage, healing or Shield right away (Taunt, traps, skipped turns, longer Chills)
-- scored almost nothing, so Auto never used them. Each ability here gets one condition. When it is true,
-- the ability gets AutoUse.BONUS on top of its measured score, so Auto picks it. When it is false, the
-- measured score alone decides, exactly as before.
--
-- Every hero ability and every evolution ability needs an entry (tests/smart_auto.luau checks this),
-- so a new hero can't ship without one. Numbers are examples, to be tuned in playtests.

export type Condition = {
	when: string, -- one of AutoUse.KINDS
	below: number?, -- allyLow: health share (0 to 1)
	row: string?, -- allyLow: only allies in this row ("Front" or "Back")
	atLeast: number?, -- enemyActsNext, enemyCount, enemiesWith: how many enemies
	effect: string?, -- enemiesWith: one of AutoUse.EFFECTS
}

local AutoUse = {}

-- Score added when an ability's condition is true. Bigger than any normal move scores, so it wins.
AutoUse.BONUS = 1

-- The condition kinds, in plain words. SmartAuto.conditionMet checks them.
AutoUse.KINDS = {
	scored = "No extra rule: used when its measured result scores best.",
	allyLow = "Another ally (in `row`, if given) is below `below` of their max health.",
	enemyActsNext = "The strongest enemy that can still act gets a turn before my next one (and at least `atLeast` enemies stand).",
	enemyCount = "At least `atLeast` enemies are standing.",
	enemiesWith = "At least `atLeast` enemies have `effect`.",
} :: { [string]: string }

-- Effects enemiesWith can look for. "debuff" = any of Burn, Poison, Mark, Chill; "buff" = any of Shield, Rally, Regen.
AutoUse.EFFECTS = {
	Burn = true, Poison = true, Mark = true, Chill = true, Shield = true, Rally = true, Regen = true,
	debuff = true, buff = true,
} :: { [string]: boolean }

local SCORED: Condition = { when = "scored" }

-- Ability id -> its condition.
AutoUse.Abilities = {
	-- Hero abilities (HeroData)
	Protect = SCORED,
	Volley = SCORED,
	Taunt = { when = "allyLow", row = "Back", below = 0.5 }, -- draw hits off a hurt back-row ally
	Bulwark = SCORED,
	Flare = SCORED,
	Detonate = SCORED,
	RibbonDance = SCORED,
	Swarm = SCORED,
	IceHook = SCORED,
	FreshBread = SCORED,
	GreatBell = SCORED,
	Charge = SCORED,
	StaticField = SCORED,
	Thunderclap = SCORED,
	EnGarde = { when = "allyLow", row = "Back", below = 0.5 }, -- Duelist's Taunt
	Flurry = SCORED,
	PullStrings = SCORED,
	Tangle = SCORED,
	LineUp = SCORED,
	LongShot = SCORED,
	WarmLight = SCORED,
	Fireflies = SCORED,
	Catalyst = SCORED,
	ToxicCloud = SCORED,
	GlacierCut = SCORED,
	IceArmor = SCORED,
	Crescendo = SCORED,
	Encore = SCORED,
	Unravel = SCORED,
	RiftTear = SCORED,
	VoidStep = SCORED,
	FastForward = SCORED,
	Rewind = SCORED,
	SlowTime = SCORED,
	Snowglobe = { when = "enemyActsNext", atLeast = 2 }, -- trap the strongest enemy before it hits; not the last one, or the fight stalls
	FlurryShake = SCORED,
	Keepsake = { when = "allyLow", below = 0.3 }, -- hide a badly hurt ally

	-- Evolution abilities (Evolutions)
	EvoRallytheRanks = SCORED,
	EvoLastBastion = { when = "allyLow", below = 0.5 },
	EvoOvercharge = SCORED,
	EvoStormFront = { when = "enemyCount", atLeast = 2 },
	EvoRiposteStance = { when = "enemyCount", atLeast = 2 },
	EvoLunge = SCORED,
	EvoMarionette = { when = "enemyActsNext" }, -- stop the strongest enemy's next turn
	EvoCutStrings = { when = "enemiesWith", effect = "buff", atLeast = 1 },
	EvoRicochet = SCORED,
	EvoExecution = SCORED,
	EvoLighthouse = SCORED,
	EvoEmberGlow = SCORED,
	EvoWildfire = SCORED,
	EvoTransmute = { when = "enemiesWith", effect = "Burn", atLeast = 2 },
	EvoElixir = SCORED,
	EvoAvalanche = SCORED,
	EvoPermafrost = { when = "enemiesWith", effect = "Chill", atLeast = 2 },
	EvoFortissimo = SCORED,
	EvoOverture = SCORED,
	EvoConvergence = SCORED,
	EvoRiftAnchor = SCORED,
	EvoParadox = SCORED,
	EvoHourglass = { when = "enemyCount", atLeast = 2 },
	EvoBlizzardGlobe = { when = "enemyCount", atLeast = 2 },
	EvoCollector = { when = "enemyActsNext", atLeast = 3 }, -- second globe, while 2 others still stand
} :: { [string]: Condition }

return AutoUse
