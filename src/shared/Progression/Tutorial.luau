--!strict
-- The guided first battle. The heroes always use their base stats, so it plays the same for everyone.

local Tutorial = {}

Tutorial.NAME = "First Battle"
Tutorial.TEAM = { Front = { "Guard" }, Back = { "Herbalist", "Stoker" } }
Tutorial.ENEMIES = { Front = { "Grunt", "Grunt" }, Back = {} :: { string } }
Tutorial.ENEMY_SCALE = 1.3 -- strong enough to hurt, too weak to win
Tutorial.ENEMY_HP_SCALE = 1.2

return Tutorial
