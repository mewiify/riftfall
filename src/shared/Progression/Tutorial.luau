--!strict
-- The guided first battle. Pyre is a guest: she is only in this fight, to show how heroes work
-- together. The heroes always use their base stats, so it plays the same for everyone.

local Tutorial = {}

Tutorial.NAME = "First Battle"
Tutorial.TEAM = { Front = { "Guard" }, Back = { "Herbalist", "Stoker", "Pyre" } }
Tutorial.ENEMIES = { Front = { "Grunt", "Grunt" }, Back = {} :: { string } }
Tutorial.ENEMY_SCALE = 1.3 -- strong enough to hurt, too weak to win
Tutorial.ENEMY_HP_SCALE = 1.2

-- The moves the player is asked to make, in order. ability 0 is a basic attack.
-- Pyre's Flare Burns everyone, so Stoker's next hit does double damage.
Tutorial.MOVES = {
	{ hero = "Pyre", step = "flare", ability = 1 },
	{ hero = "Guard", step = "attack", ability = 0 },
	{ hero = "Pyre", step = "detonate", ability = 2 },
	{ hero = "Guard", step = "protect", ability = 1 },
}

return Tutorial
