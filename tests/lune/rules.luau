-- Runs every rule test without Studio: `lune run tests/lune/rules` in the repo folder. Any broken rule stops it with an error.
require("./roblox")("tests/social_checks.luau") -- audit fixes: social request checks
require("./roblox")("tests/input_checks.luau") -- request shapes the server accepts (audit fixes)
require("./roblox")("tests/duo_rejoin.luau") -- leaving and rejoining a Duo fight
require("./roblox")("tests/codex_credit.luau") -- Codex combos pay only the hero's own player
require("./roblox")("tests/codex_hints.luau") -- Codex pages for found combos, hints for missing ones
require("./roblox")("tests/saves.luau") -- save upkeep (src/server/SaveMigrations.luau)
require("./roblox")("tests/security.luau") -- audit fixes: store caches, request limits, input checks
local load = require("./roblox")
for _, name in { "rules", "dailies", "winter", "duo", "stars", "tips", "featured", "autofill", "erasure", "heroes", "unitfilter", "navalerts", "newheroes", "seasonclock", "guildbrowse", "boards", "controller", "stat_lines", "guildgoals", "analytics", "smart_auto", "challenge", "welcome_back", "live_news", "savedteams" } do
	load("tests/" .. name .. ".luau")
end
require("./events")
require("./erasure_stores")
load("tests/passives.luau")
load("tests/evolutions.luau") -- every 5-star option, in a fight and on the save
require("./replays")
require("./roblox")("tests/weekly_board.luau") -- weekly board reads (src/server/WeeklyBoard.luau)
load("tests/summoning.luau")
require("./roblox")("tests/wipe.luau") -- private-test wipe (src/server/BetaWipe.luau)
require("./winter_floors")
require("./live_events")
require("./practice") -- practice fights on the Units page
load("tests/shop_prices.luau") -- Robux prices on the shop buttons
