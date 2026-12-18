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

-- The player falls into a fight that is already going (Earl, 2026-12-18): everyone starts hurt.
-- No Burn yet, or Stoker's double hit would come before Pyre teaches it.
Tutorial.START_HP = { P = 0.72, E = 0.68 }
-- The talk before the first lesson. The words are in Tutorial.client.luau, under these names.
Tutorial.OPENING = { "fallen", "reply", "easy", "hello" }

function Tutorial.setScene(battle: any)
	for _, unit in battle.units do
		unit.hp = math.max(1, math.floor(unit.maxHp * Tutorial.START_HP[unit.side]))
	end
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
