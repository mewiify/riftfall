--!strict
-- The guided first battle. Pyre is a guest: she joins after the first round, to show how
-- heroes work together, and leaves when the fight ends. The heroes always use their base stats, so it plays the same for everyone.

local Tutorial = {}

Tutorial.NAME = "First Battle"
Tutorial.TEAM = { Front = { "Guard" }, Back = { "Herbalist", "Stoker" } }
Tutorial.GUEST = { hero = "Pyre", row = "Back" }
Tutorial.ENEMIES = { Front = { "Grunt", "Grunt" }, Back = {} :: { string } }
Tutorial.ENEMY_SCALE = 1.3 -- strong enough to hurt, too weak to win
Tutorial.ENEMY_HP_SCALE = 1.6

-- The player falls into a fight that is already going (Earl, 2026-12-18): everyone starts hurt
-- and carrying effects. No Burn yet, or Stoker's double hit would come before Pyre teaches it.
-- The fight ends on Pyre's Detonate (Earl, 2026-12-20): the first Grunt falls early, so the team's Burn piles
-- onto the second one, which is left with less health than Detonate deals. tests/rules.luau checks it.
Tutorial.START_HP = { P = 0.72, E = { 0.28, 0.65 } } -- E: each Grunt, in slot order
Tutorial.START_SHIELD = 0.06 -- Guard's leftover Shield, a share of max health: it breaks in a hit or two, before Protect
-- The talk before the first lesson. The words are in Tutorial.client.luau, under these names.
Tutorial.OPENING = { "fallen", "reply", "outsider", "where", "mess", "easy", "hello" }

function Tutorial.setScene(battle: any)
	local heroes, grunts = {}, {}
	for _, unit in battle.units do
		if unit.side == "P" then
			unit.hp = math.max(1, math.floor(unit.maxHp * Tutorial.START_HP.P))
			heroes[unit.def.id] = unit
		else
			table.insert(grunts, unit)
			unit.hp = math.max(1, math.floor(unit.maxHp * Tutorial.START_HP.E[#grunts]))
		end
	end
	local events = {} -- nobody sees these: the effects were there before the player arrived
	local guard, herbalist, stoker = heroes.Guard, heroes.Herbalist, heroes.Stoker
	battle:addShield(guard, math.floor(guard.maxHp * Tutorial.START_SHIELD), guard.id, events)
	battle:addRegen(stoker, herbalist.id, events)
	battle:addPoison(grunts[1], herbalist, events)
	battle:addMark(grunts[2], guard, events)
	battle:addPoison(herbalist, grunts[2], events)
end

-- The moves the player is asked to make, in order. ability 0 is a basic attack.
-- Pyre's Flare Burns everyone, so Stoker's next hit does double damage.
Tutorial.MOVES = {
	{ hero = "Guard", step = "attack", ability = 0 },
	{ hero = "Pyre", step = "flare", ability = 1 },
	{ hero = "Guard", step = "protect", ability = 1 },
	{ hero = "Pyre", step = "detonate", ability = 2 },
}

return Tutorial
