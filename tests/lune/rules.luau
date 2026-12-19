-- Runs every rule test without Studio: `lune run tests/lune/rules` in the repo folder. Any broken rule stops it with an error.
require("./roblox")("tests/duo_rejoin.luau") -- leaving and rejoining a Duo fight
require("./roblox")("tests/codex_credit.luau") -- Codex combos pay only the hero's own player
require("./roblox")("tests/saves.luau") -- save upkeep (src/server/SaveMigrations.luau)
local load = require("./roblox")
for _, name in { "rules", "dailies", "winter", "duo", "stars", "tips", "featured" } do
	load("tests/" .. name .. ".luau")
end
require("./events")
