-- Roblox image IDs for the loading screen. The source PNGs are in art/LoadingScreen, with upload steps
-- in the README there. An uploaded image can't be replaced: upload the new file and change its ID here.
-- While any ID in Scene is 0 the loading screen stays off and the game opens as it did before.

local Art = {}

Art.Scene = {
	Sky = 0,
	Meadow = 0,
	Logo = 0, -- the Riftfall logo without its star
	Icon = 0,
	Star1 = 0, -- the star, from the logo's own star to white heat: 3 x 3 cells
	Star2 = 0, -- the hottest stages, then three spark dots
	Strike1 = 0,
	Strike2 = 0,
	Strike3 = 0,
	Arcs = 0,
	CloudsNight = 0,
	CloudsStorm = 0,
	CloudsDawn = 0,
	CloudDecks = 0,
	Glow = 0,
}

-- A hero with 0 here is left out of the shuffle until its picture is uploaded.
Art.Heroes = {
	Pyre = 0,
	Warden = 0,
	FrostKnight = 0,
	Tracker = 0,
	Guard = 0,
	Herbalist = 0,
	Stoker = 0,
	Skater = 0,
	Drummer = 0,
	Brawler = 0,
	Acrobat = 0,
	Beekeeper = 0,
	StormCaller = 0,
	Sniper = 0,
	Alchemist = 0,
}

-- The first pictures on screen. The rest download while these play.
Art.First = { "Icon", "Star1", "Star2", "Glow", "Sky", "Logo", "Strike1", "Strike2", "Strike3", "Arcs" }

function Art.ready()
	for _, id in pairs(Art.Scene) do
		if id == 0 then
			return false
		end
	end
	return true
end

function Art.uri(id)
	return "rbxassetid://" .. string.format("%.0f", id)
end

-- One of the 18 cells in the two star sheets: 0 to 14 are the star from cool to hot, 15 to 17 are sparks.
function Art.cell(index)
	local sheet = index < 9 and "Star1" or "Star2"
	local i = index % 9
	return Art.uri(Art.Scene[sheet]), Vector2.new(i % 3 * 341, math.floor(i / 3) * 341), Vector2.new(341, 341)
end

return Art
