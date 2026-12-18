--!strict
-- The heroes that have art, by hero id. Each one is a module called <id>Art next to this file.
-- To add a hero's art, add the module and put its id in this list; every screen picks it up from here.

local IDS = {
	"Pyre", "Tracker", "Warden", "Stoker", "Guard", "Herbalist", "Brawler", "Skater", "Sniper",
	"Duelist", "Riftwalker", "StormCaller", "Drummer", "Beekeeper", "Acrobat", "FrostKnight", "Alchemist",
}

local HeroArt: { [string]: any } = {}
for _, id in IDS do
	HeroArt[id] = require(script.Parent:WaitForChild(id .. "Art")) :: any
end

return HeroArt
