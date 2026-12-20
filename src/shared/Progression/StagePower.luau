--!strict
-- Made by tests/lune/stage_power.luau from the nightly balance test; do not edit by hand.
-- Per campaign stage: the weakest stat multiplier that wins with any 5 heroes (all), and with only
-- the 3 starter heroes in 3 slots (starters, chapters 1-2 only). Rules.recommendedPower uses them.
return {
	{ all = 1, starters = 1 }, -- 1-1
	{ all = 1, starters = 1 }, -- 1-2
	{ all = 1, starters = 1 }, -- 1-3
	{ all = 1, starters = 1.24 }, -- 1-4
	{ all = 1, starters = 1.15 }, -- 1-5
	{ all = 1, starters = 1.72 }, -- 1-6
	{ all = 1, starters = 1.7 }, -- 1-7
	{ all = 1, starters = 1.88 }, -- 1-8
	{ all = 1, starters = 2.11 }, -- 1-9
	{ all = 1.15, starters = 2.34 }, -- 1-10 Mini-boss
	{ all = 1.15, starters = 2.68 }, -- 2-1
	{ all = 1.3, starters = 2.96 }, -- 2-2
	{ all = 1.24, starters = 2.99 }, -- 2-3
	{ all = 1.24, starters = 3.24 }, -- 2-4
	{ all = 1.4, starters = 3.45 }, -- 2-5
	{ all = 1.24, starters = 3.59 }, -- 2-6
	{ all = 1.32, starters = 3.63 }, -- 2-7
	{ all = 1.32, starters = 3.73 }, -- 2-8
	{ all = 1.32, starters = 3.9 }, -- 2-9
	{ all = 1.45, starters = 4.23 }, -- 2-10 Boss
	{ all = 1.56, starters = nil }, -- 3-1
	{ all = 1.56, starters = nil }, -- 3-2
	{ all = 1.56, starters = nil }, -- 3-3
	{ all = 1.51, starters = nil }, -- 3-4
	{ all = 1.48, starters = nil }, -- 3-5
	{ all = 1.68, starters = nil }, -- 3-6
	{ all = 1.6, starters = nil }, -- 3-7
	{ all = 1.79, starters = nil }, -- 3-8
	{ all = 1.8, starters = nil }, -- 3-9
	{ all = 2.2, starters = nil }, -- 3-10 Boss
	{ all = 2.25, starters = nil }, -- 4-1
	{ all = 2.25, starters = nil }, -- 4-2
	{ all = 2.36, starters = nil }, -- 4-3
	{ all = 2.25, starters = nil }, -- 4-4
	{ all = 2.44, starters = nil }, -- 4-5
	{ all = 2.25, starters = nil }, -- 4-6
	{ all = 2.6, starters = nil }, -- 4-7
	{ all = 2.61, starters = nil }, -- 4-8
	{ all = 2.6, starters = nil }, -- 4-9
	{ all = 2.99, starters = nil }, -- 4-10 Boss
	{ all = 2.81, starters = nil }, -- 5-1
	{ all = 2.96, starters = nil }, -- 5-2
	{ all = 2.96, starters = nil }, -- 5-3
	{ all = 2.99, starters = nil }, -- 5-4
	{ all = 2.81, starters = nil }, -- 5-5
	{ all = 2.9, starters = nil }, -- 5-6
	{ all = 2.68, starters = nil }, -- 5-7
	{ all = 3.24, starters = nil }, -- 5-8
	{ all = 2.9, starters = nil }, -- 5-9
	{ all = 3.14, starters = nil }, -- 5-10 Boss
}
