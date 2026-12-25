--!strict
-- The heroes that have art, by hero id. Each one is a module called <id>Art next to this file.
-- To add a hero's art, add the module and put its id in this list; every screen picks it up from here.

local IDS = {
	"Pyre", "Tracker",  "Stoker", "Guard", "Herbalist", "Brawler",  
	"Duelist", "Riftwalker",  "Drummer", "Baker", "Beekeeper", "Acrobat", "FrostKnight", "Alchemist",
}

local HeroArt: { [string]: any } = {}
for _, id in IDS do
	HeroArt[id] = require(script.Parent:WaitForChild(id .. "Art")) :: any
end

for id,art in require(script.Parent:WaitForChild("ShortlistArt")).heroes do HeroArt[id]=art end
return HeroArt
