-- The hero spotlight: who can appear while the game loads, and the tip shown beside them.
-- Nudge moves a hero sideways so its body, not its weapon, sits in the middle.

return {
	{ id = "Pyre", name = "Pyre", nudge = 0, tip = "Flare Burns every enemy. Detonate ends those Burns on one target and deals the damage at once." },
	{ id = "Warden", name = "Warden", nudge = 0, tip = "Opens the battle by shielding the front row, then Taunts enemies to keep the team safe." },
	{ id = "FrostKnight", name = "Frost Knight", nudge = -10, tip = "In front, double damage to Chilled enemies. In back, every attack Chills them all." },
	{ id = "Tracker", name = "Tracker", nudge = 0, tip = "Every hit Poisons and Marks the target. Volley strikes all enemies together." },
	{ id = "Guard", name = "Guard", nudge = 0, tip = "Shrugs off part of every hit. Protect gives your weakest ally a Shield." },
	{ id = "Herbalist", name = "Herbalist", nudge = 0, tip = "Every attack also gives your weakest ally Regen." },
	{ id = "Stoker", name = "Stoker", nudge = 0, tip = "Attacks Burn the target. Enemies another ally Burned take at least double damage from Stoker." },
	{ id = "Skater", name = "Skater", nudge = 0, tip = "Attacks Chill the target. Act before the target and the Chill lasts longer." },
	{ id = "Baker", name = "Baker", nudge = 0, tip = "Fresh Bread heals the whole team and grants Regen." },
	{ id = "Drummer", name = "Drummer", nudge = 0, tip = "Opens every battle by giving the front row Rally." },
	{ id = "Brawler", name = "Brawler", nudge = 0, tip = "The more health Brawler has lost, the harder every hit lands." },
	{ id = "Acrobat", name = "Acrobat", nudge = 0, tip = "Attacks jump past the front row to hit the back. Ribbon Dance strikes whoever has the least health." },
	{ id = "Beekeeper", name = "Beekeeper", nudge = 0, tip = "Swarm hits and Poisons every enemy. When a Poisoned enemy falls, the Poison spreads." },
	{ id = "StormCaller", name = "Storm Caller", nudge = 0, tip = "After each attack, lightning strikes every other enemy that has a debuff." },
	{ id = "Sniper", name = "Sniper", nudge = 0, tip = "Always aims at the enemy with the least health. Once per round, acts again after defeating a Marked one." },
	{ id = "Alchemist", name = "Alchemist", nudge = 0, tip = "Attacks Poison the target. Catalyst deals all that Poison at once and heals the team." },
}
