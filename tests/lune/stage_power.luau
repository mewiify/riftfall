-- Writes src/shared/Progression/StagePower.luau from the nightly baseline: for each campaign stage, the
-- weakest stat multiplier that wins (the content suite's "campaign.power" and "campaign.starterPower").
-- The defeat screen turns it into a recommended team power. Run after `--update-baseline` moves them:
--   lune run tests/lune/stage_power
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local load = require("./roblox")
local Campaign = load("src/shared/Progression/Campaign.luau")
local base = serde.decode("json", fs.readFile("tests/nightly/baseline.json")).full
local lines = {
	"--!strict",
	"-- Made by tests/lune/stage_power.luau from the nightly balance test; do not edit by hand.",
	"-- Per campaign stage: the weakest stat multiplier that wins with any 5 heroes (all), and with only",
	"-- the 3 starter heroes in 3 slots (starters, chapters 1-2 only). Rules.recommendedPower uses them.",
	"return {",
}
for i, stage in Campaign do
	local all = base["content.campaign.power." .. stage.name]
	local starters = base["content.campaign.starterPower." .. stage.name]
	assert(all, "no baseline for " .. stage.name)
	table.insert(lines, string.format("\t{ all = %s, starters = %s }, -- %s", tostring(all), if starters then tostring(starters) else "nil", stage.name))
end
table.insert(lines, "}")
fs.writeFile("src/shared/Progression/StagePower.luau", table.concat(lines, "\n") .. "\n")
print("Wrote StagePower.luau for " .. #Campaign .. " stages")
