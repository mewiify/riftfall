-- Runs every rule test without Studio: `lune run tests/lune/rules` in the repo folder. Any broken rule stops it with an error.
require("./roblox")("tests/saves.luau") -- save upkeep (src/server/SaveMigrations.luau)
require("./roblox")("tests/wipe.luau") -- private-test wipe (src/server/BetaWipe.luau)
local load = require("./roblox")
for _, name in { "rules", "dailies", "winter", "duo", "stars", "tips", "featured", "autofill" } do
	load("tests/" .. name .. ".luau")
end
require("./events")
