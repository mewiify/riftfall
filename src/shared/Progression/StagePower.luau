--!strict
-- Made by tests/lune/stage_power.luau from the nightly balance test; do not edit by hand.
-- Per campaign stage: the weakest stat multiplier that wins with any 5 heroes (all), and with only
-- the 3 starter heroes in 3 slots (starters, chapters 1-2 only). Rules.recommendedPower uses them.
return {
	{ all = 1, starters = 1 }, -- 1-1
	{ all = 1, starters = 1 }, -- 1-2
	{ all = 1, starters = 1 }, -- 1-3
	{ all = 1, starters = 1.24 }, -- 1-4
	{ all = 1, starters = 1.08 }, -- 1-5
	{ all = 1, starters = 1.68 }, -- 1-6
	{ all = 1, starters = 1.6 }, -- 1-7
	{ all = 1, starters = 1.91 }, -- 1-8
	{ all = 1, starters = 1.96 }, -- 1-9
	{ all = 1.15, starters = 2.24 }, -- 1-10 Mini-boss
	{ all = 1.08, starters = 2.55 }, -- 2-1
	{ all = 1.16, starters = 2.81 }, -- 2-2
	{ all = 1.08, starters = 2.81 }, -- 2-3
	{ all = 1.15, starters = 3.07 }, -- 2-4
	{ all = 1.33, starters = 3.36 }, -- 2-5
	{ all = 1.24, starters = 3.63 }, -- 2-6
	{ all = 1.3, starters = 3.42 }, -- 2-7
	{ all = 1.4, starters = 3.8 }, -- 2-8
	{ all = 1.43, starters = 3.73 }, -- 2-9
	{ all = 1.33, starters = 4.03 }, -- 2-10 Boss
	{ all = 1.56, starters = nil }, -- 3-1
	{ all = 1.52, starters = nil }, -- 3-2
	{ all = 1.56, starters = nil }, -- 3-3
	{ all = 1.51, starters = nil }, -- 3-4
	{ all = 1.64, starters = nil }, -- 3-5
	{ all = 1.56, starters = nil }, -- 3-6
	{ all = 1.52, starters = nil }, -- 3-7
	{ all = 1.61, starters = nil }, -- 3-8
	{ all = 1.79, starters = nil }, -- 3-9
	{ all = 2.07, starters = nil }, -- 3-10 Boss
	{ all = 2.34, starters = nil }, -- 4-1
	{ all = 2.34, starters = nil }, -- 4-2
	{ all = 2.44, starters = nil }, -- 4-3
	{ all = 2.49, starters = nil }, -- 4-4
	{ all = 2.36, starters = nil }, -- 4-5
	{ all = 2.44, starters = nil }, -- 4-6
	{ all = 2.49, starters = nil }, -- 4-7
	{ all = 2.71, starters = nil }, -- 4-8
	{ all = 2.44, starters = nil }, -- 4-9
	{ all = 2.96, starters = nil }, -- 4-10 Boss
	{ all = 2.84, starters = nil }, -- 5-1
	{ all = 2.86, starters = nil }, -- 5-2
	{ all = 2.92, starters = nil }, -- 5-3
	{ all = 2.96, starters = nil }, -- 5-4
	{ all = 3.07, starters = nil }, -- 5-5
	{ all = 3, starters = nil }, -- 5-6
	{ all = 2.75, starters = nil }, -- 5-7
	{ all = 3.24, starters = nil }, -- 5-8
	{ all = 3.28, starters = nil }, -- 5-9
	{ all = 3.48, starters = nil }, -- 5-10 Boss
}
