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
	Riftwalker = { Body1 = 79432004730463, Body2 = 133645071019081, Slash = 91826401404227, Rift = 94092802815602, Bits = 78930581091451, Puffs = 110183003377102, Poses = 135341533417209, Ghost = 100853685627740, Burn = 90186770605229, Venom = 71617116246787, Frost = 85320412137057, Orbs = 117300287534297, HaloA = 78237695926500, HaloB = 100943723119928, Seal = 103780348663462, Card = 78752168855413, Smoke = 96660357691608 },
	Skater = { Parts = 122988753200259, Icons = 103392621198356 },
	Sniper = { Parts = 76603238797640, Icons = 102769815807094 },
	Stoker = { Parts = 96324809150137, Icons = 114975591449602 },
	StormCaller = { Parts = 75662604371532 },
	Tracker = { Parts = 113845439714822, Icons = 135477881191881 },
	Warden = { Parts = 138840237168591, Icons = 87184163136130 },
}

-- Old looks that no screen draws any more: HeroArt uses the ShortlistArt and Black Tower art instead.
-- Their IDs stay listed so the old modules still load, but nobody downloads them.
local UNUSED: { [string]: { [string]: boolean } } = {
	Warden = { Parts = true, Icons = true },
	Skater = { Parts = true, Icons = true },
	Sniper = { Parts = true, Icons = true },
	StormCaller = { Parts = true },
	Guard = { Parts = true },
	Pyre = { Parts = true, Icons = true, Body1 = true, Body2 = true }, -- the Fire Dancer keeps only the spell sheets
}

-- Start downloading at once so heroes don't pop in late. The first battle's characters go first.
task.spawn(function()
	local first, rest = {}, {}
	for hero, sheets in IDS do
		local list = if hero == "Guard" or hero == "Herbalist" or hero == "Stoker" or hero == "Grunt" then first else rest
		for sheet, id in sheets do
			if not (UNUSED[hero] and UNUSED[hero][sheet]) then
				table.insert(list, "rbxassetid://" .. id)
			end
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
