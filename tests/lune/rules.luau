-- Runs every rule test without Studio: `lune run tests/lune/rules` in the repo folder. Any broken rule stops it with an error.
require("./roblox")("tests/duo_rejoin.luau") -- leaving and rejoining a Duo fight
require("./roblox")("tests/codex_credit.luau") -- Codex combos pay only the hero's own player
require("./roblox")("tests/saves.luau") -- save upkeep (src/server/SaveMigrations.luau)
require("./roblox")("tests/security.luau") -- audit fixes: store caches, request limits, input checks
local load = require("./roblox")
load("tests/passives.luau")
require("./replays")
for _, name in { "rules", "dailies", "winter", "duo", "stars", "tips", "featured", "autofill" } do
	load("tests/" .. name .. ".luau")
end
require("./events")
load("tests/summoning.luau")
