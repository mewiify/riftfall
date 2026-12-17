--!strict
-- Roblox image IDs for the hero and enemy picture sheets, owned by the Cryptic Art Studios group.
-- The source PNGs are in art/HeroSheets. An uploaded image can't be replaced: upload the new sheet
-- and change its ID here.

local IDS: { [string]: { [string]: number } } = {
	Acrobat = { Parts = 113902544825678 },
	Alchemist = { Parts = 93406571128583, Icons = 72437998478482 },
	Beekeeper = { Parts = 105412090990588 },
	Brawler = { Parts = 99149250254572, Icons = 133841092749010 },
	Drummer = { Parts = 101523272490048 },
	FrostKnight = { Parts = 118333882477035 },
	Grunt = { Parts = 103379792292174 },
	Guard = { Parts = 124193209738901, Icons = 92762795763218 },
	Herbalist = { Parts = 108267654102320, Icons = 127309941801766 },
	Pyre = { Parts = 111233449998716, Icons = 87761922796221, Body1 = 72310823680664, Body2 = 93574404443447, Boom = 120048427805650, Pillar = 105817153245368, Flames = 124017879008504, Sprites = 131658124497702 },
	Skater = { Parts = 122988753200259, Icons = 103392621198356 },
	Sniper = { Parts = 76603238797640, Icons = 102769815807094 },
	Stoker = { Parts = 96324809150137, Icons = 114975591449602 },
	StormCaller = { Parts = 75662604371532 },
	Tracker = { Parts = 113845439714822, Icons = 135477881191881 },
	Warden = { Parts = 138840237168591, Icons = 87184163136130 },
}

-- Start downloading at once so heroes don't pop in late. The first battle's characters go first.
task.spawn(function()
	local first, rest = {}, {}
	for hero, sheets in IDS do
		local list = if hero == "Guard" or hero == "Herbalist" or hero == "Stoker" or hero == "Grunt" then first else rest
		for _, id in sheets do
			table.insert(list, "rbxassetid://" .. id)
		end
	end
	local provider = game:GetService("ContentProvider")
	provider:PreloadAsync(first)
	provider:PreloadAsync(rest)
end)

local ArtImages = {}

function ArtImages.content(hero: string, sheet: string): Content
	return Content.fromAssetId(IDS[hero][sheet])
end

return ArtImages
