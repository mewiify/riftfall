--!strict
-- Made by tests/lune/stage_power.luau from the nightly balance test; do not edit by hand.
-- Per campaign stage: the weakest stat multiplier that wins with any 5 heroes (all), and with only
-- the 3 starter heroes in 3 slots (starters, chapters 1-2 only). Rules.recommendedPower uses them.
return {
	{ all = 1, starters = 1 }, -- 1-1
	{ all = 1, starters = 1 }, -- 1-2
	{ all = 1, starters = 1 }, -- 1-3
	{ all = 1, starters = 1.15 }, -- 1-4
	{ all = 1, starters = 1.15 }, -- 1-5
	{ all = 1, starters = 1.68 }, -- 1-6
	{ all = 1, starters = 1.68 }, -- 1-7
	{ all = 1.08, starters = 1.79 }, -- 1-8
	{ all = 1.24, starters = 1.98 }, -- 1-9
	{ all = 1.56, starters = 2.11 }, -- 1-10 Mini-boss
	{ all = 1.56, starters = 2.65 }, -- 2-1
	{ all = 1.82, starters = 3.01 }, -- 2-2
	{ all = 1.64, starters = 2.92 }, -- 2-3
	{ all = 1.88, starters = 3.14 }, -- 2-4
	{ all = 1.79, starters = 3.24 }, -- 2-5
	{ all = 1.88, starters = 3.59 }, -- 2-6
	{ all = 1.98, starters = 3.42 }, -- 2-7
	{ all = 2.07, starters = 3.77 }, -- 2-8
	{ all = 2.04, starters = 3.89 }, -- 2-9
	{ all = 1.88, starters = 4.21 }, -- 2-10 Boss
	{ all = 1.98, starters = nil }, -- 3-1
	{ all = 2.28, starters = nil }, -- 3-2
	{ all = 2.28, starters = nil }, -- 3-3
	{ all = 2.55, starters = nil }, -- 3-4
	{ all = 2.68, starters = nil }, -- 3-5
	{ all = 2.36, starters = nil }, -- 3-6
	{ all = 2.68, starters = nil }, -- 3-7
	{ all = 2.81, starters = nil }, -- 3-8
	{ all = 3.07, starters = nil }, -- 3-9
	{ all = 3.07, starters = nil }, -- 3-10 Boss
	{ all = 3.07, starters = nil }, -- 4-1
	{ all = 2.96, starters = nil }, -- 4-2
	{ all = 3.07, starters = nil }, -- 4-3
	{ all = 2.99, starters = nil }, -- 4-4
	{ all = 3.07, starters = nil }, -- 4-5
	{ all = 3.07, starters = nil }, -- 4-6
	{ all = 3.07, starters = nil }, -- 4-7
	{ all = 3.07, starters = nil }, -- 4-8
	{ all = 3.54, starters = nil }, -- 4-9
	{ all = 3.07, starters = nil }, -- 4-10 Boss
	{ all = 3.45, starters = nil }, -- 5-1
	{ all = 3.54, starters = nil }, -- 5-2
	{ all = 3.54, starters = nil }, -- 5-3
	{ all = 3.54, starters = nil }, -- 5-4
	{ all = 3.54, starters = nil }, -- 5-5
	{ all = 3.54, starters = nil }, -- 5-6
	{ all = 4.21, starters = nil }, -- 5-7
	{ all = 4.23, starters = nil }, -- 5-8
	{ all = 4.11, starters = nil }, -- 5-9
	{ all = 3.54, starters = nil }, -- 5-10 Boss
}
