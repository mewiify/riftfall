--!strict
-- Role-based evolution: what each 5-star option does in a fight, and picking one on the save.
-- Run: lune run tests/lune/rules
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Effects = require(Shared.Combat.Effects)
local Evolutions = require(Shared.Combat.Evolutions)
local HeroData = require(Shared.Combat.HeroData)
local Evolution = require(Shared.Progression.Evolution)

local ATK, HP = 1000, 100000

-- A fight where everyone has 1,000 attack and 100,000 health, so shares are easy to read.
local function fight(team: any, evo: any?, enemies: any?, start: boolean?): any
	local b = BattleEngine.new(team, enemies or { Front = { "Grunt" }, Back = { "Slinger" } }, { tieFirst = "P", heroEvo = evo }) :: any
	b.round, b.started = 1, not start
	for _, u in b.units do
		u.atk, u.maxHp, u.hp, u.spd = ATK, HP, HP, 100
	end
	return b
end
local function get(b: any, id: string): any
	for _, u in b.units do
		if u.def.id == id then
			return u
		end
	end
	error("no " .. id)
end
local function attack(b: any, u: any): { any }
	b.turn += 1
	b.current = u
	return b:resolveAction(0)
end
local function use(b: any, u: any, ability: string): { any }
	b.turn += 1
	b.current = u
	for i, a in u.def.abilities do
		if a.id == ability then
			u.cooldowns[i] = 0
			return b:resolveAction(i)
		end
	end
	error(u.def.id .. " has no " .. ability)
end
local function near(got: number, want: number, what: string)
	assert(math.abs(got - want) <= 2, string.format("%s: got %s, wanted %s", what, tostring(got), tostring(want)))
end
local function lost(u: any): number
	return u.maxHp - u.hp
end
-- The same measurement with and without an option.
local function compare(hero: string, key: string, measure: (evo: any) -> number): (number, number)
	return measure(nil), measure({ [hero] = key })
end

-- 1. Which options each hero gets
local WANT = { DPS = "Power Dot", Tank = "Health Tough Bodyguard", Support = "Effects Quick Extra", Healer = "Heals Overflow" }
for id, def in HeroData do
	local keys = {}
	for _, option in Evolutions.ByHero[id] do
		table.insert(keys, option.key)
		assert(option.id == id .. "." .. option.key and #option.name > 0 and #option.text > 0, option.id .. " is complete")
	end
	local want = WANT[def.class or ""]
	assert(want, id .. " has a role with evolutions")
	if #def.abilities == 0 then
		want = string.gsub(want, " Quick", "")
	end
	assert(table.concat(keys, " ") == want, id .. " options: " .. table.concat(keys, " "))
	assert(not Evolutions.pathId(id, "A") and not Evolutions.pathId(id, "B") and not Evolutions.pathId(id, nil), id .. ": the old paths are gone")
	assert(Evolutions.def(def, id .. ".A") == def, id .. " on an old path fights unevolved")
end

-- 2. DPS
for id, def in HeroData do
	if def.class == "DPS" then
		assert(Evolutions.def(def, id .. ".Power").atk == math.floor(def.atk * 1.2), id .. " Power")
	end
end
for hero, field in { Stoker = "burns", Pyre = "burns", Tracker = "poisons", Alchemist = "poisons" } do
	local plain, evolved = compare(hero, "Dot", function(evo)
		local b = fight({ Front = { hero }, Back = {} }, evo)
		attack(b, get(b, hero))
		for _, u in b.units do
			if #u[field] > 0 then
				assert(#u[field] == 1, hero .. " still gives one " .. field)
				return u[field][1].dmg
			end
		end
		error(hero .. " gave no " .. field)
	end)
	near(evolved, plain * 1.35, hero .. " Damage over time")
end
do
	local b = fight({ Front = { "Lancer" }, Back = {} }, { Lancer = "Dot" })
	local lancer, grunt, slinger = get(b, "Lancer"), get(b, "Grunt"), get(b, "Slinger")
	b:hit(lancer, grunt, 100, true, {})
	b:hit(lancer, grunt, 100, true, {})
	b:hit(lancer, slinger, 100, true, {})
	assert(#grunt.poisons == 1 and #slinger.poisons == 0, "one Poison a turn, on the first hit")
	near(grunt.poisons[1].dmg, ATK * Effects.POISON_RATIO, "a normal Poison")
	b.turn += 1
	b:hit(lancer, slinger, 100, false, {})
	assert(#slinger.poisons == 1, "and another next turn")
end

-- 3. Tank
for id, def in HeroData do
	if def.class == "Tank" then
		assert(Evolutions.def(def, id .. ".Health").hp == math.floor(def.hp * 1.15), id .. " Health")
	end
end
do
	local plain, evolved = compare("Warden", "Tough", function(evo)
		local b = fight({ Front = { "Warden" }, Back = {} }, evo)
		b:applyDamage(get(b, "Warden"), 10000, "E1", "burn", {})
		return lost(get(b, "Warden"))
	end)
	near(evolved, plain * 0.88, "Tough, on Burn too")

	local b = fight({ Front = { "Guard", "Warden" }, Back = { "Stoker" } }, { Warden = "Bodyguard" })
	local warden, stoker = get(b, "Warden"), get(b, "Stoker")
	b:applyDamage(stoker, 10000, "E1", "attack", {})
	near(lost(stoker), 7000, "Bodyguard takes 30% off the ally's hit")
	near(lost(warden), 3000 * 0.5 * 0.92, "and takes it at half damage, less his own 8%")
	b:applyDamage(stoker, 10000, "E1", "burn", {})
	near(lost(stoker), 17000, "Burn is not a hit")
	warden.trapped = 1
	b:applyDamage(stoker, 10000, "E1", "ability", {})
	near(lost(stoker), 27000, "not from inside a snow globe")
	warden.trapped, warden.hp = 0, 1
	b:applyDamage(stoker, 10000, "E1", "ability", {})
	assert(not warden.alive, "a Bodyguard can fall for an ally")

	-- Two Bodyguards share hits on others, but never pass one hit back and forth.
	b = fight({ Front = { "Guard", "Warden" }, Back = { "Stoker" } }, { Warden = "Bodyguard", Guard = "Bodyguard" })
	local events = {}
	b:applyDamage(get(b, "Stoker"), 10000, "E1", "attack", events)
	assert(#events == 2, "one share, one hit")

	assert(Evolutions.damageReduction({ def = HeroData.Guard, evo = "Guard.Tough" }, 0.38) == Evolutions.Tuning.REDUCTION_CAP, "never more than 40% in total")
end

-- 4. Support
do
	local function rally(hero: string, evo: any): number
		local b = fight({ Front = { "Stoker" }, Back = { hero } }, evo)
		b:addRally(get(b, "Stoker"), get(b, hero).id, {})
		return Effects.POWER_BASE.Rally + get(b, "Stoker").rallyPower
	end
	near(rally("Brewer", { Brewer = "Effects" }) * 1000, rally("Brewer", nil) * 1350, "Stronger effects: Rally")
	near(rally("Bellringer", { Bellringer = "Effects" }) * 1000, rally("Bellringer", nil) * 2000, "Stronger effects: Bellringer's is twice as strong")

	local plain, evolved = compare("SnowglobeKeeper", "Effects", function(evo)
		local b = fight({ Front = { "Guard" }, Back = { "SnowglobeKeeper" } }, evo)
		use(b, get(b, "SnowglobeKeeper"), "SnowDome")
		return get(b, "Guard").shield
	end)
	near(evolved, plain * 1.35, "Stronger effects: Shield")
	plain, evolved = compare("Puppeteer", "Effects", function(evo)
		local b = fight({ Front = { "Puppeteer" }, Back = {} }, evo)
		local grunt, slinger = get(b, "Grunt"), get(b, "Slinger")
		grunt.burns = { { dmg = 1000, ticks = 2, source = "x" } }
		b:copyEffects(grunt, slinger, get(b, "Puppeteer"), {})
		return slinger.burns[1].dmg
	end)
	near(evolved, plain * 1.7, "Stronger effects: copied Burn")
	plain, evolved = compare("IceFisher", "Effects", function(evo)
		local b = fight({ Front = { "IceFisher" }, Back = {} }, evo)
		b:addMark(get(b, "Grunt"), get(b, "IceFisher"), {})
		return (Effects.MARK_BONUS + get(b, "Grunt").markPower) * 1000
	end)
	near(evolved, plain * 2, "Stronger effects: Mark")
end
for id, def in HeroData do
	if def.class == "Support" then
		for i, ability in Evolutions.def(def, id .. ".Quick").abilities do
			assert(ability.cooldown == math.max(1, def.abilities[i].cooldown - 1), id .. " Quick: " .. ability.name)
		end
	end
end
do -- Extra target
	local b = fight({ Front = { "Stoker", "Guard" }, Back = { "Brewer", "Pyre" } }, { Brewer = "Extra" })
	get(b, "Guard").atk, get(b, "Pyre").atk = 3000, 2000
	attack(b, get(b, "Brewer"))
	assert(get(b, "Guard").rally > 0 and get(b, "Pyre").rally > 0 and get(b, "Stoker").rally == 0, "Brewer: the two highest attacks")
	b = fight({ Front = { "Warden", "Guard" }, Back = { "Brewer", "Pyre" } }, { Brewer = "Extra" })
	get(b, "Guard").atk, get(b, "Warden").atk, get(b, "Pyre").atk = 3000, 4000, 500
	attack(b, get(b, "Brewer"))
	assert(get(b, "Pyre").rally > 0 and get(b, "Warden").rally > 0 and get(b, "Guard").rally == 0, "Brewer: the damage dealer first, like before evolving")

	b = fight({ Front = { "Guard" }, Back = { "Drummer", "Pyre", "Stoker" } }, { Drummer = "Extra" }, nil, true)
	get(b, "Pyre").atk = 2000
	b:startTurn()
	assert(get(b, "Guard").rally > 0 and get(b, "Pyre").rally > 0 and get(b, "Stoker").rally == 0, "Drummer: one ally in the back row too")

	local two = { Front = { "Grunt", "Brute" }, Back = { "Slinger" } }
	b = fight({ Front = { "Guard" }, Back = { "IceFisher" } }, { IceFisher = "Extra" }, two)
	use(b, get(b, "IceFisher"), "IceHook")
	local first, second = get(b, "Grunt"), get(b, "Brute")
	if first.hp > second.hp then
		first, second = second, first
	end
	assert(first.chill > 0 and second.chill > 0 and get(b, "Slinger").chill == 0, "Ice Hook Chills the enemy beside its target")
	near(lost(second), lost(first) * 0.25, "for a quarter of the damage")

	b = fight({ Front = { "Guard" }, Back = { "Puppeteer" } }, { Puppeteer = "Extra" }, two)
	for _, id in { "Grunt", "Brute" } do
		get(b, id).burns = { { dmg = 10, ticks = 2, source = "x" } }
	end
	get(b, "Brute").burns = {}
	b:setFocus(1, get(b, "Grunt").id)
	attack(b, get(b, "Puppeteer"))
	assert(#get(b, "Brute").burns == 1 and #get(b, "Slinger").burns == 1, "Puppeteer copies to two enemies")

	for _, hero in { "Conductor", "Timekeeper", "SnowglobeKeeper", "Bellringer" } do
		b = fight({ Front = { "Guard" }, Back = { hero } }, { [hero] = "Extra" }, two)
		attack(b, get(b, hero))
		local a, c = lost(get(b, "Grunt")), lost(get(b, "Brute"))
		near(math.min(a, c), 600, hero .. " hits a second enemy")
		assert(math.max(a, c) >= 1000 and lost(get(b, "Slinger")) == 0, hero .. " hits its target in full")
	end

	b = fight({ Front = { "Guard" }, Back = { "Bellringer", "Stoker" } }, { Bellringer = "Extra" })
	for _, id in { "Guard", "Stoker" } do
		get(b, id).chill = 2
	end
	table.insert(b.queue, 1, get(b, "Bellringer").id)
	b:startTurn()
	for _, id in { "Guard", "Stoker" } do
		assert(get(b, id).chill == 0 and get(b, id).rally > 0, "Bellringer clears two allies: " .. id)
	end
end

-- 5. Healer
do
	local function healed(hero: string, evo: any): number
		local b = fight({ Front = { "Guard" }, Back = { hero } }, evo)
		get(b, "Guard").hp = 1000
		b:heal(get(b, "Guard"), 1000, get(b, hero).id, {})
		return get(b, "Guard").hp - 1000
	end
	near(healed("Baker", { Baker = "Heals" }), 1350, "Strong heals")
	near(healed("Herbalist", { Herbalist = "Heals" }), 2000, "Strong heals: Herbalist's are twice as strong")
	near(healed("Baker", { Baker = "Overflow" }), 1000, "Overflow leaves the heal alone")

	local plain, evolved = compare("Baker", "Heals", function(evo)
		local b = fight({ Front = { "Guard" }, Back = { "Baker" } }, evo)
		local guard = get(b, "Guard")
		guard.hp = 1000
		b:addRegen(guard, get(b, "Baker").id, {})
		table.insert(b.queue, 1, guard.id)
		b:startTurn()
		return guard.hp - 1000
	end)
	near(evolved, plain * 1.35, "Strong heals: Regen")

	local function shield(hero: string, amount: number, evo: any): number
		local b = fight({ Front = { "Guard" }, Back = { hero } }, evo)
		b:heal(get(b, "Guard"), amount, get(b, hero).id, {})
		return get(b, "Guard").shield
	end
	assert(shield("Baker", 5000, nil) == 0, "no Shield without Overflow")
	near(shield("Baker", 5000, { Baker = "Overflow" }), 5000, "Overflow keeps the extra healing")
	near(shield("Baker", 50000, { Baker = "Overflow" }), 15000, "up to 15% of max health")
	local own = HeroData.Lamplighter.passive.value or 0
	near(shield("Lamplighter", 50000, { Lamplighter = "Overflow" }), HP * (own + 0.15), "on top of Lamplighter's passive")
	near(shield("Lamplighter", 5000, { Lamplighter = "Overflow" }), 5000, "the extra healing counts once")
end

-- 6. Picking an option on the save
do
	local dupes, cores = Evolution.cost("Guard")
	local hero: any = { stars = 5, dupes = dupes, evo = nil }
	assert(Evolution.problem("Guard", hero, "Tough", cores) == nil, "ready to evolve")
	assert(Evolution.problem("Guard", hero, "Power", cores), "not another role's option")
	assert(Evolution.problem("Guard", hero, "A", cores), "not an old path")
	assert(Evolution.problem("Guard", hero, "Tough", cores - 1), "needs the Cores")
	assert(Evolution.problem("Guard", { stars = 5, dupes = dupes - 1 }, "Tough", cores), "needs the copies")
	assert(Evolution.problem("Guard", { stars = 4, dupes = dupes }, "Tough", cores), "needs 5 stars")
	assert(Evolution.button("Guard", nil) == "Evolve")

	-- Already evolved on an old path: paid, unevolved in fights, free to pick.
	local old: any = { stars = 5, dupes = 0, evo = "B" }
	assert(Evolution.problem("Guard", old, "Tough", 0) == nil and Evolution.button("Guard", "B") == "Choose", "an old path picks again for free")
	assert(next(Evolution.choices({ Guard = old })) == nil, "an old path does nothing in a fight")

	old.evo = "Tough"
	assert(Evolution.problem("Guard", old, "Tough", 0) and Evolution.problem("Guard", old, "Health", 0) == nil, "swapping is free")
	assert(Evolution.choices({ Guard = old }).Guard == "Tough" and Evolution.button("Guard", "Tough") == "Evolved")
end

print("evolutions: all checks passed")
