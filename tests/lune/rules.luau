-- Runs every rule test without Studio: `lune run tests/lune/rules` in the repo folder. Any broken rule stops it with an error.
require("./roblox")("tests/saves.luau") -- save upkeep (src/server/SaveMigrations.luau)
local load = require("./roblox")
load("tests/passives.luau") -- passive triggers and star scaling
require("./replays") -- the current passives play exactly as recorded
for _, name in { "rules", "dailies", "winter", "duo", "stars", "tips", "featured", "autofill" } do
	load("tests/" .. name .. ".luau")
end
require("./events")
