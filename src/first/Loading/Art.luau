-- Roblox image IDs for the loading screen, owned by the Cryptic Art Studios group. The source PNGs are in art/LoadingScreen, with upload steps
-- in the README there. An uploaded image can't be replaced: upload the new file and change its ID here.
-- While any ID in Scene is 0 the loading screen stays off and the game opens as it did before.

local Art = {}

Art.Scene = {
	Sky = 120985083864987,
	Meadow = 86983761189516,
	Logo = 125695922234573, -- the Riftfall logo without its star
	Icon = 100001382861216,
	Star1 = 110813264009296, -- the star, from the logo's own star to white heat: 3 x 3 cells
	Star2 = 135380331053147, -- the hottest stages, then three spark dots
	Strike1 = 85926069748242,
	Strike2 = 75898340194076,
	Strike3 = 111442384931150,
	Arcs = 125940914932863,
	CloudsNight = 125687420897599,
	CloudsStorm = 123998038143701,
	CloudsDawn = 113017246231351,
	CloudDecks = 74659863834309,
	Glow = 99225978197641,
}

-- A hero with 0 here is left out of the shuffle until its picture is uploaded.
Art.Heroes = {
	Pyre = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 130041913172405)
	Warden = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 76160203620346)
	FrostKnight = 125777747089548,
	Tracker = 105655264994465,
	Guard = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 92084381270678)
	Herbalist = 75738148058787,
	Stoker = 76157552475349,
	Skater = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 70481370173329)
	Drummer = 87980618278912,
	Brawler = 77419805395296,
	Acrobat = 109406803675468,
	Beekeeper = 73329595919632,
	StormCaller = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 99022870174587)
	Sniper = 0, -- new look in art/LoadingScreen, waiting for upload (old picture was 132044286890979)
	Alchemist = 129786430433970,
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
