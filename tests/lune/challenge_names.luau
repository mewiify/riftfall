--!strict
-- Daily Challenge names: 10 kinds x 25 names. The name is the only hint the
-- player gets, so each one points at its kind's synergy without naming a hero
-- or a trait. The first name in each list is the one Gabr approved.
return {
	thaw = {
		"Thaw Before Dawn", "Frozen Pond Waltz", "Chattering Teeth", "Cold Hands, Warm Heart", "Breath You Can See",
		"Frost on the Window", "First Skate of Winter", "Icicle Season", "Shivering Ranks", "Rink at Midnight",
		"Brittle as Ice", "Numb Fingers", "Cold Snap", "Glazed Lake", "Blue Lips, Thin Coats",
		"Winter Bites Hardest", "Ice Cracks Underfoot", "Hoarfrost Morning", "The Long Freeze", "Figure Eights",
		"Too Cold to Run", "Sleet and Shivers", "Chilled to the Bone", "Polar Night", "Skates and Sharp Winds",
	},
	kindling = {
		"Kindling Pile", "Autumn Leaf Heap", "One Spark Away", "Bonfire Eve", "Crackle and Pop",
		"Matchstick Grove", "Summer Drought", "Brittle Branches", "Where There's Smoke", "Hearth Too Hungry",
		"Sawdust Floor", "Fanning the Embers", "Dead Wood Forest", "Hay Bale Harvest", "Ember Dance",
		"Paper Lanterns", "Rain Hasn't Come", "Firewood Stack", "Toasted Marshmallows", "Thatched Roof Village",
		"Old Oak, Thin Bark", "Smoldering Stumps", "Sparks in the Straw", "Feed the Coals", "Parched Pinewood",
	},
	hunt = {
		"Moonlit Hunt", "Limping Herd", "Follow the Footprints", "X Marks the Spot", "No Place to Hide",
		"Easy Pickings", "Bullseye Morning", "Stragglers at Dusk", "Open Field, No Cover", "Spotted in the Clearing",
		"Weakest of the Pack", "Torches in the Thicket", "Scent on the Wind", "One Arrow, One Target", "Tired Paws",
		"Painted Targets", "Long Shot at Sunset", "Lantern on the Trail", "Tracks in Fresh Snow", "Picked Off One by One",
		"Clear Line of Sight", "Circle the Weary", "Nowhere Left to Run", "Fox in the Open", "Barely Standing",
	},
	ironwall = {
		"Iron Wall, Soft Core", "Rust from Within", "Armor Can't Stop a Sting", "Thick Skin, Thin Lungs", "Honey and Venom",
		"Hive Behind the Shield", "Slow Rot", "A Drop in the Cup", "Bee in the Helmet", "Cracks You Can't See",
		"Tough Hide, Sour Drink", "Bitter Tonic", "Patience Beats Plate", "Knights in the Swamp", "Bolted Doors, Open Windows",
		"Swarm the Fortress", "Vat of Green", "What Swords Can't Do", "Hammers Won't Help", "Seep Through the Seams",
		"Rusty Hinges", "Stinging Nettles", "Moat of Murk", "Fog Through the Visor", "Outlast the Bastion",
	},
	storm = {
		"Storm Season", "Thunder Over the Crowd", "Doomed from the Start", "Lightning Loves a Crowd", "Bad Omens Gather",
		"Black Cat Parade", "Static in the Air", "Every Bolt Jumps", "Hexed Horde", "Rain on the Rabble",
		"Unlucky Thirteen", "Spark Between Them All", "Copper Rooftops", "Thunderhead Rising", "Branded Before Battle",
		"Hairs on End", "Broken Mirror March", "Gathering Clouds", "Flash Before the Rumble", "Jinxed Army",
		"Too Many in the Rain", "Kite in a Tempest", "Ill Winds", "Crackling Skies", "Ladders Walked Under",
	},
	shadow = {
		"The Big One's Shadow", "Pull the Giant's Strings", "Bigger They Are", "Topple the Tallest", "Gentle Giant Gone Astray",
		"Ogre Takes a Bow", "Friend or Foe", "Biggest Bully in Town", "Swing at the Wrong Crowd", "Borrowed Fists",
		"A Mountain on a Thread", "Their Own Worst Enemy", "Colossus Turned Around", "Strongest Arm, Wrong Way", "Long Shadow at Dusk",
		"Giant in the Doorway", "Big Hands, No Mind", "Hand Inside the Glove", "Turncoat Titan", "Lend Me Your Strength",
		"Boulder Rolls Back", "One Brute, Many Friends", "Heavy Feet, Light Touch", "The Lumbering Lump", "Strings Attached",
	},
	backdoor = {
		"Open Back Door", "Over the Wall", "Leap the Hedge", "Mind the Back Row", "Through the Kitchen Window",
		"Vault the Fence", "Garden Gate Left Open", "Long Reach", "Around the Back", "Skip the Line",
		"Spear Past the Shields", "Cartwheel Over Trouble", "Behind the Curtain", "Sneak Past the Doorman", "Railing Hop",
		"Bandages Behind Bricks", "Who Patches Them Up?", "Pole Over the Parapet", "Backstage Pass", "Tumble Through the Ranks",
		"The Tent at the Rear", "Ladder to the Loft", "Ignore the Front Steps", "Chimney Visit", "Hopscotch Over Helmets",
	},
	hour = {
		"Every Hour at Once", "One of Each, Please", "Full Collection", "Clockwork Rainbow", "Third Bell Twice",
		"A Little of Everything", "Mixed Bag", "Every Third Chime", "Tick, Tock, Tick Again", "Time Loops Back",
		"Common to Mythic", "Grandfather Clock Gathering", "From Copper to Crown", "All Walks of Life", "Sundial Shuffle",
		"Hourglass Flipped", "Patchwork Party", "Rewind the Moment", "Second Chance at Noon", "Five Shades of Rare",
		"Odds and Ends", "Cuckoo Clock Choir", "Midnight Strikes Twice", "Dial Every Number", "Assorted Sweets",
	},
	papercuts = {
		"Death by Papercuts", "Thousand Tiny Pinpricks", "Swarm of Gnats", "Trade Blow for Blow", "Bruised but Grinning",
		"Mosquito Evening", "Riposte at Dawn", "Sore Knuckles", "Answer Every Jab", "Tickle Fight Gone Wrong",
		"Grit Your Teeth", "Pebbles in Your Boots", "Quick Little Fists", "Pecked by Sparrows", "What Doesn't Topple You",
		"Return to Sender", "Nibbled All Over", "Scrappy Comeback", "Pins and Needles", "Hailstones on a Tin Roof",
		"Fencing Lesson", "Every Scratch Counts", "Back Against the Ropes", "Second Wind Scrapper", "Stung a Hundred Ways",
	},
	shine = {
		"Shine Through", "Lantern Against the Bog", "Glow Beats Gloom", "Bricks and Candlelight", "Antidote Sunrise",
		"Spitting Toads", "Shield of Light", "Overflowing Cup", "Fen of Fumes", "Bright Wall, Green Fog",
		"Hiss in the Reeds", "Healthier Than Healthy", "Mortar and Moonbeams", "Wick and Wall", "Marsh Lights",
		"Golden Glow Armor", "Venom Meets Daylight", "Sunlit Ramparts", "Sickly Fen", "Light Is the Best Medicine",
		"Cobras Spit, Candles Glow", "Builders at Daybreak", "Warded by the Glow", "Halo of Plenty", "Glowing Through the Haze",
	},
}
