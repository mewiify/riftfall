--!strict
-- The campaign story: place names, stage names, boss names and the scenes around the fights.
-- The words are Earl's approved scripts (vault, 04 World/Story). Don't reword them here.
-- The first letters of the stage names in chapters 3 and 4 spell hidden messages, so keep the
-- names and their order exactly.
--
-- A scene is a list of beats:
--   { "Guard", "Hi." }          someone speaks. "" is the narrator.
--   { "Skater|Guard", "Hi." }   the first of these heroes on the team speaks. The last one always can.
--   { has = { "Skater" }, beats = { ... }, otherwise = { ... } }  depends on any of these heroes being on the team
--   { bell = { 2, 1, 2 }, next = "The Spill" }  the Workshop bell rings: 2 is high, 1 is low
--   { look = "sky" }            changes the picture: "sky", "frozen" or "white"
--   { part = true }             Skip jumps to here

export type Beat = { [any]: any }
export type Scene = { Beat }
export type Chapter = { place: string, boss: string?, stages: { string }, before: { [number]: Scene }, after: { [number]: Scene } }
export type Layout = { Front: { string }, Back: { string } }

local Campaign = require(script.Parent:WaitForChild("Campaign"))

local function with(hero: string, beats: Scene, otherwise: Scene?): Beat
	return { has = { hero }, beats = beats, otherwise = otherwise }
end
-- Plays only when none of these heroes are on the team.
local function without(heroes: { string }, beats: Scene): Beat
	return { has = heroes, beats = {}, otherwise = beats }
end

local CHAPTERS: { Chapter } = {
	{
		place = "The Glade",
		stages = { "Landing Field", "Broken Fence", "Windmill Hill", "Goo Creek", "The Deal", "Sheep Meadow", "Cracked Road", "Floating Field", "Under the Tear", "The Glade's Heart" },
		before = {
			[1] = {
				{ "", "A puff of purple smoke. A tall, skinny man in a long coat full of gears coughs his way out of it." },
				{ "Morrow", "<i>(cough)</i> Ugh. Too much smoke. Every time." },
				{ "Morrow", "So. You're the hero." },
				{ "Morrow", "I was hoping for someone taller." },
				{ "Guard", "Who are you?" },
				{ "Morrow", "I'm the one who brought you here. You're welcome." },
				{ "Morrow", "Now go hit those things. Quickly, please. They're eating my fence." },
				{ "Guard", "The swordsmen too? Are they yours?" },
				{ "Morrow", "Mine? I don't <i>hire</i>. I <i>build</i>." },
				{ "Morrow", "<i>(squinting at them)</i> ...Then who's paying them?" },
			},
			[2] = {
				{ "Stoker|Guard", "Where are we?" },
				{ "Morrow", "Wending. The best world. Hills, clocks, tea." },
				{ "Morrow", "And you are... Gary?" },
				{ "Guard", "Guard." },
				{ "Morrow", "That's what I said." },
				{ "Morrow", "Also monsters. Ignore the monsters. Or, no, don't ignore them. Hit them." },
			},
			[3] = {
				with("Herbalist", {
					{ "Herbalist", "The flowers here are sad." },
					{ "Morrow", "Flowers don't get sad." },
					{ "Herbalist", "These ones are." },
				}, {
					{ "Guard", "Quiet out here." },
					{ "Morrow", "It's peaceful! Ignore the monsters." },
				}),
			},
			[4] = {
				{ "Guard", "Strong ones in front. Everyone else behind." },
				{ "Guard", "Front row keeps the back row safe." },
				{ "Morrow", "Yes, yes, very wise. Hit things." },
			},
			[5] = {
				{ "Morrow", "Right. Here's the deal." },
				{ "Morrow", "I made these creatures. The Strays." },
				{ "Morrow", "I made them to take over Wending." },
				{ "Guard", "...You <i>what?</i>" },
				{ "Morrow", "It was a very good plan! Then they ran away." },
				{ "Morrow", "Now they're everywhere, and they're clogging up the Rift." },
				{ "Morrow", "That's the big crack. The one that brought you here." },
				{ "Morrow", "Round up the Strays, and the Rift opens wider." },
				{ "Morrow", "When it's open all the way, you go home." },
				{ "Morrow", "Everyone wins." },
				{ "Morrow", "Mostly me." },
				-- Morrow answers Stoker's question, so both lines need Stoker.
				with("Stoker", {
					{ "Stoker", "And if we say no?" },
					{ "Morrow", "Then the Strays are still between you and home. Your choice. Tea?" },
				}),
			},
			[6] = {
				{ "", "A shepherd stands perfectly still in the middle of a whistle, grey as stone." },
				{ "Herbalist|Guard", "Is he... okay?" },
				{ "Morrow", "He's fine. He's paused." },
				{ "Guard", "Paused?" },
				{ "Morrow", "Don't poke him. Keep walking." },
			},
			[7] = {
				{ "Morrow", "Mind the cracks. They go deeper than they look." },
				{ "Guard", "How deep?" },
				{ "Morrow", "Don't fall in and you'll never find out." },
			},
			[9] = {
				with("Stoker", {
					{ "Stoker", "I know that sound." },
					{ "Stoker", "Sounds hungry." },
				}, {
					{ "Guard", "That crack hums like it's hungry." },
				}),
				{ "Morrow", "Don't be silly. Cracks don't get hungry." },
				{ "Morrow", "<i>(quietly)</i> Not this one. Probably." },
			},
			[10] = {
				{ "Morrow", "Oh, that's a big one." },
				{ "Morrow", "That's... a lot of Strays in one place." },
				{ "Guard", "Behind me. All of you." },
			},
		},
		after = {
			[1] = {
				{ "Morrow", "Not bad. Not good. Not bad." },
			},
			[5] = {
				{ "Guard", "I don't trust him." },
				{ "Guard", "But I want to go home. So we fight." },
			},
			[8] = {
				{ "", "The beaten Strays turn into glowing specks and float up into the crack." },
				with("Herbalist", {
					{ "Herbalist", "There was a boy in that. Skipping stones." },
					{ "Herbalist", "Where do they go?" },
					{ "Morrow", "Recycling." },
					{ "Herbalist", "That's not an answer." },
					{ "Morrow", "It's a very good answer. It's just not the whole answer." },
				}, {
					{ "Guard", "Where do they go?" },
					{ "Morrow", "Recycling. Don't worry about it." },
				}),
			},
			[10] = {
				{ "Guard", "Everyone okay? Count heads." },
				{ "Morrow", "Well done. Truly. Gold stars. Go rest." },
				{ "", "The heroes walk off. Morrow stays behind, looking up at the crack." },
				{ "Morrow", "<i>(quietly)</i> Good. Good." },
				{ "Morrow", "Just a little more." },
				{ bell = { 2, 1, 2 }, next = "The Spill" },
			},
		},
	},
	{
		place = "The Spill",
		boss = "Caretaker",
		stages = { "Breakfast Street", "Puddleby Square", "The Mender's Lane", "Windy Gate", "Cherry Orchard", "Hide-and-Seek Woods", "The Old Bell Church", "Muck Mill", "The Scraped Knee", "The Spill's Heart" },
		before = {
			[1] = {
				{ "", "People stand in doorways and at tables, grey and still as statues." },
				{ "Skater|Guard", "Are they okay?" },
				{ "Morrow", "They're fine. They're paused." },
				{ "Guard", "You said that about the shepherd." },
				{ "Morrow", "And I was right about the shepherd! Keep walking." },
			},
			[2] = {
				{ "Pyre|Guard", "Hellooo? Can you hear me?" },
				{ "Morrow", "Don't poke the townsfolk." },
				{ "Guard", "How do we wake them up?" },
				{ "Morrow", "...We'll get to that." },
			},
			[3] = {
				{ "Herbalist|Guard", "Look. It's bandaging its friend." },
				{ "Herbalist|Guard", "Like a dad does." },
				{ "Morrow", "It's a <i>Mender</i>. It fixes the others. Hit it first." },
			},
			[4] = {
				{ "Guard", "That one's like me." },
				{ "Morrow", "It's a Shieldbearer. It's nothing like you. It's much better made." },
				{ "Guard", "Thanks." },
			},
			[5] = {
				{ "Guard", "Is it... spitting cherry pits?" },
				{ "Morrow", "<i>Poison</i> cherry pits. I was very thorough." },
			},
			[6] = {
				{ "", "Trees, fog, quiet. A twig snaps behind the team, in the back row." },
				with("Tracker", { { "Tracker", "Found you." } }, { { "Guard", "Gotcha." } }),
				{ "", "For one second it looks happy, like a kid who was finally found. Then it attacks." },
			},
			[7] = {
				{ "", "A small stone church. A huge bronze bell hangs in the tower, silent." },
				with("Falconer", {
					{ "Falconer", "That carving. A monk with a falcon." },
					{ "Falconer", "A round, grumpy falcon." },
				}, {
					{ "Guard", "Old place. Feels like it's holding its breath." },
				}),
				{ "Morrow", "Bellkeepers. Old monks. They rang bells. Very boring. Moving on." },
			},
			[8] = {
				{ "Morrow", "Right. This is... Puddlebottom." },
				{ "Guard", "Puddleby." },
				{ "Morrow", "That's what I said." },
				{ "Morrow", "I used to come here every week. For the... For something. Buns, maybe." },
			},
			[9] = {
				{ "", "A frozen father kneels in front of a frozen little girl with a scraped knee. But his hands are empty." },
				with("Herbalist", {
					{ "Herbalist", "Oh." },
					{ "Herbalist", "The Mender. Its memory. It came from <i>him</i>." },
					{ "Herbalist", "Somebody took his moment." },
				}, {
					{ "Guard", "His hands are empty. Like he forgot what he was doing." },
				}),
				{ "", "Everyone turns to Morrow. Morrow is looking at the ground." },
				{ "Morrow", "...We should keep moving." },
				{ "Guard", "Morrow." },
				{ "Morrow", "I said we should keep moving." },
			},
			[10] = {
				{ "Morrow", "That's the Caretaker. It takes care of all the others." },
				{ "Guard", "Then we take out the helpers first." },
				{ "Morrow", "Look at you, learning." },
			},
		},
		after = {
			[2] = {
				{ "Guard", "New plan. We clear out the Strays. Then we wake these people." },
				{ "Morrow", "That's not the plan. The plan is the Rift." },
				{ "Guard", "It's <i>my</i> plan." },
			},
			[3] = {
				with("Herbalist", { { "Herbalist", "I touched it. I saw a dad. \"There. All better.\"" } }, { { "Guard", "That one went quietly." } }),
			},
			[5] = {
				{ "Stoker|Guard", "Why would anyone make a monster that spits cherries?" },
				{ "Morrow", "I didn't pick the moments. The moments picked—" },
				{ "Morrow", "Never mind. Next field." },
			},
			[6] = {
				{ "Morrow", "Lurkers. Sneaky. They go for the back." },
				{ "Herbalist|Guard", "It looked so happy when we found it." },
				{ "Morrow", "Well, it's not anymore." },
				{ "Morrow", "...That came out meaner than I meant." },
			},
			[10] = {
				{ "", "From where it stood, a small, tinny tune starts to play: an old music box, slightly out of tune." },
				{ "", "Morrow stops. He stares at the spot. He doesn't make a joke." },
				{ "Guard", "Morrow?" },
				{ "Morrow", "...Go rest." },
				{ bell = { 1, 2 }, next = "The Frozen Harbor" },
			},
		},
	},
	{
		place = "The Frozen Harbor",
		boss = "Icebreaker",
		stages = { "Whitecap Pier", "Rimeway", "Eelmarket", "Netmender's Row", "Icehouse", "Skaters' Run", "Harbor Bell", "Eastern Floe", "Ropewalk", "Edge of the Ice" },
		before = {
			[1] = {
				{ "", "A whole fishing town of blue roofs and frozen boats is jammed sideways into a grassy hillside." },
				with("Skater", { { "Skater", "That's... my house. Why is my HOUSE here?" } }),
				with("IceFisher", { { "IceFisher", "That's my boat. That's my whole harbor." } }),
				without({ "Skater", "IceFisher" }, { { "Guard", "That town isn't from Wending. Look at the roofs." } }),
				{ "Morrow", "Ah. Yes. That. That's new. Newish." },
			},
			[2] = {
				{ "", "A girl in a scarf is frozen mid-yell, mouth wide open, pointing." },
				with("Skater", {
					{ "Skater", "That's my sister." },
					{ "Skater", "She looks SO silly." },
					{ "Skater", "...I'm gonna tell her when she wakes up. <i>(quietly)</i> She's gonna wake up, right?" },
				}, {
					{ "Guard", "They're frozen too. Just like the village." },
				}),
				{ "Guard", "She'll wake up. We'll make sure." },
			},
			[3] = {
				{ "", "Morrow picks up a scrap of cloth from the snow: stars and old map lines. He stares at it." },
				{ "Guard", "You know that pattern?" },
				{ "Morrow", "No. I don't know. It's... nice. Somebody liked maps." },
				{ "", "He folds it into his pocket without thinking." },
			},
			[4] = {
				with("IceFisher", {
					{ "IceFisher", "It's my fault." },
					{ "IceFisher", "I hooked something under the ice. Something huge." },
					{ "IceFisher", "I didn't let go. I pulled the whole harbor in." },
					-- Ice Fisher answers Skater, so both lines need Skater.
					with("Skater", {
						{ "Skater", "No you didn't! A lady fell out of the sky and grabbed your line!" },
						{ "IceFisher", "Kids say a lot of things." },
					}),
				}, {
					{ "Guard", "Somebody here was fishing when it happened. Line's still in the hole." },
				}),
			},
			[6] = {
				{ "", "A little bakery. A frozen baker reaches toward an oven." },
				with("Baker", {
					{ "Baker", "Wait. Everyone, wait." },
					{ "Baker", "That bread is still warm." },
					{ "Baker", "Bread doesn't stay warm in a dead oven. Something in there is still <i>happening</i>." },
					{ "Baker", "These people aren't gone. They're just... very slow." },
				}, {
					{ "Guard", "It's still warm." },
					{ "Guard", "They're still in there. All of them." },
				}),
				{ "Morrow", "<i>(very quietly)</i> Of course they are." },
			},
			[7] = {
				{ "FrostKnight|Guard", "Morrow. Look at me." },
				{ "FrostKnight|Guard", "Did your Rift bring this town here?" },
				{ "Morrow", "...The Rift is hungry. A <i>little</i>." },
				{ "Morrow", "It takes what's near the heroes too. Sometimes." },
				{ "Morrow", "Rarely." },
				{ "Morrow", "Mostly." },
				{ "Guard", "Which is it?" },
				{ "Morrow", "...Mostly." },
			},
			[8] = {
				with("Riftwalker", {
					{ "Riftwalker", "I've been here." },
					{ "Riftwalker", "I fell here. A long time ago. Someone's line caught me." },
					{ "Riftwalker", "A child gave me a knot. Or was that another world? So many children..." },
					{ "", "They hold up a lucky knot tied into their coat." },
					with("Skater", { { "Skater", "That's MY knot!" } }),
				}, {
					{ "Guard", "The ice here is cracked in a star shape. Like something heavy landed." },
				}),
			},
			[9] = {
				{ "Morrow", "Two more fights and this harbor's clear. Then the Rift opens a little wider, and we're that much closer to home!" },
				with("Brawler", {
					{ "Brawler", "Whose home?" },
					{ "Morrow", "...Yours. Obviously. Everybody's." },
				}, {
					{ "Guard", "You said \"we\". Where's <i>your</i> home, Morrow?" },
					{ "Morrow", "Right here. Unfortunately." },
				}),
			},
			[10] = {
				{ "Morrow", "The Icebreaker. Keep it cold. It hates the cold." },
				with("Skater", {
					{ "Skater", "Everything here is cold!" },
					{ "Morrow", "Then you've got lots to work with!" },
				}),
			},
		},
		after = {
			[5] = {
				{ "", "Two frozen streets split ahead. Guard stops." },
				{ "Guard", "Left." },
				{ "Morrow", "How do you know that?" },
				{ "Guard", "...I don't." },
				{ "Morrow", "Well, I'm the expert. We go right." },
				{ "", "A Stray waddles out from the right-hand street." },
				{ "Morrow", "We go left." },
			},
			[10] = {
				{ "", "The Rift flares, and the frozen town on the hill shudders, as if the Rift tugged at it." },
				{ "FrostKnight|Guard", "When your Rift is full..." },
				{ "FrostKnight|Guard", "...do we go home?" },
				{ "FrostKnight|Guard", "Or does it take our homes too?" },
				{ "", "Morrow opens his mouth. Closes it." },
				{ "Morrow", "...Next chapter." },
				{ bell = { 2, 2, 1 }, next = "The Clockworks" },
			},
		},
	},
	{
		place = "The Clockworks",
		boss = "Assembly Line",
		stages = { "Tick Hall", "Oil Stairs", "Belt Nine", "Idle Yard", "Nursery", "Last Shift", "Inventory", "Vault of Jars", "Engine Floor", "Spring Room" },
		before = {
			[1] = {
				{ "Morrow", "Welcome to the Clockworks! My old workshop. Well, my old <i>factory</i>. Well, my old—don't touch anything." },
				{ "Guard", "This is where you made them." },
				{ "Morrow", "This is where I <i>built</i> them. Very different. Building is much more respectable." },
				{ "Morrow", "Shut down the big spring at the end, and no more Strays. Easy!" },
			},
			[2] = {
				{ "", "Half-built Strays sit on a stopped conveyor belt: a body with no arms, a head with one eye." },
				with("Puppeteer", {
					{ "Puppeteer", "They're not finished." },
					{ "Puppeteer", "Nobody finished them. They don't even know what they're for." },
				}, {
					{ "Guard", "That one's only half made. It's still trying to stand up." },
				}),
				{ "Morrow", "Don't feel sorry for them. They're scrap." },
				{ "Morrow", "...Mostly scrap." },
			},
			[3] = {
				with("Duelist", {
					{ "Duelist", "Morrow. You built an army to conquer a world." },
					{ "Duelist", "I challenge you. Dawn. Rapiers." },
					{ "Morrow", "It's always dawn somewhere. No." },
					{ "Duelist", "Coward." },
					{ "Morrow", "<i>Busy</i> coward. Big difference." },
				}, {
					{ "Brawler|Guard", "You built an army. To take over the world." },
					{ "Morrow", "To take over the <i>clocks</i>. The world just happened to be attached." },
				}),
			},
			[4] = {
				{ "", "A courtyard full of rusted carts. Three tunnels lead off." },
				with("Sniper", {
					{ "Sniper", "Middle tunnel. The left one floods." },
					{ "Morrow", "How would <i>you</i> know that?" },
					{ "Sniper", "Lucky guess." },
					{ "Morrow", "...Middle tunnel." },
				}, {
					{ "Guard", "Three tunnels. <i>(sniffs)</i> Left one smells like a swamp. Middle." },
				}),
			},
			[5] = {
				{ "Herbalist|Guard", "There's a bedroom in here. A kid's bedroom." },
				with("Skater", { { "Skater", "Whoa. Someone <i>lived</i> in the factory?" } }),
				{ "", "Crayon drawings on the wall. A tall man, a woman with a map, a small boy, all holding hands." },
				{ "Morrow", "Don't touch those." },
				{ "Guard", "Who's the boy?" },
				{ "Morrow", "I said <i>don't touch those.</i>" },
			},
			[6] = {
				with("Sniper", {
					{ "Sniper", "He had a son." },
					{ "Sniper", "Ask him where the son is." },
				}, {
					{ "Guard", "<i>(holding a tiny shoe found on the stairs)</i> There was a kid here. Not long ago." },
				}),
				{ "", "Everyone looks at Morrow. He keeps walking." },
			},
			[7] = {
				{ "Guard", "Morrow. Where's the boy?" },
				{ "Morrow", "Not now." },
				{ "Guard", "Where is he?" },
				{ "Morrow", "I AM TRYING TO FIX IT!" },
				{ "", "Every clock on the wall stutters for one tick." },
				{ "Morrow", "<i>(quietly)</i> I'm trying to fix it." },
				{ "Morrow", "Can we please just... keep going." },
			},
			[8] = {
				{ "", "Shelves of glass jars, floor to ceiling, each with a label in Morrow's handwriting." },
				{ "", "\"Tuesday, 2 o'clock, nothing much.\" \"Boy skipping stones.\" \"Piano up the hill.\" \"Hide-and-seek, never found.\"" },
				with("Herbalist", {
					{ "Herbalist", "These are the Strays. Every jar. These are what they were." },
				}, {
					{ "Guard", "He kept them in jars. Like jam." },
				}),
				{ "", "One jar sits alone on a high shelf, empty. The label just says: <b>\"W. Laugh.\"</b>" },
				{ "Guard", "Who's W?" },
				{ "Morrow", "<i>(squinting at it)</i> I... don't know." },
				{ "Morrow", "I don't know. Isn't that funny." },
				{ "", "He doesn't laugh." },
				with("Duelist", {
					{ "Duelist", "Morrow. Whatever you did, there are two words for it." },
					{ "Morrow", "Not <i>now</i>." },
				}),
			},
			[9] = {
				{ "", "The great factory clock fills a whole wall. Its giant hand sweeps around." },
				with("Drummer", {
					{ "Drummer", "Listen. Count with me." },
					{ "Drummer", "...fifty-nine, sixty..." },
					{ "", "One more tick." },
					{ "Drummer", "Sixty-one." },
				}),
				with("Conductor", { { "Conductor", "I hear it too. There's an extra beat in this world." } }),
				without({ "Drummer", "Conductor" }, {
					{ "Guard", "<i>(counting under breath)</i> ...sixty. And... one more? That clock's broken." },
					{ "Morrow", "It's not broken. It's always done that. Since..." },
					{ "Morrow", "It's always done that." },
				}),
				with("Brewer", {
					{ "Brewer", "I dreamed about a clock like this. It was made of cheese." },
					{ "Morrow", "Thank you, Brewer. Very helpful." },
				}),
			},
			[10] = {
				{ "Morrow", "The Assembly Line. It rebuilds the others. Break it, and the factory's done for good." },
				{ "Guard", "You're sure? You want it gone?" },
				{ "Morrow", "...Yes. Break it." },
			},
		},
		after = {
			[10] = {
				{ "", "One last jar rolls off the end of the belt and stops at Guard's feet. It's empty." },
				{ "", "On the inside of the glass is a small handprint. A child's." },
				{ "Morrow", "Go rest." },
				{ "Guard", "Morrow..." },
				{ "Morrow", "<i>Please.</i>" },
				{ bell = { 1, 1 }, next = "The Workshop" },
			},
		},
	},
	{
		place = "The Workshop",
		boss = "First Mistake",
		stages = { "Front Door", "Shelf Hall", "Map Room", "The Portrait", "Tea Kitchen", "Letter Desk", "Jar Cellar", "The Big Jar", "Broken Glass", "The Door" },
		before = {
			[1] = {
				{ "", "Over the door, a sign: \"MORROW &amp; SON\". The \"&amp; SON\" is painted over, badly. You can still read it." },
				{ "Morrow", "Last chapter! Home time! Everybody wipe your feet." },
				{ "Morrow", "And nobody touch the big jar." },
				{ "Guard", "What big jar?" },
				{ "Morrow", "You'll know it when you see it. Don't touch it." },
			},
			[2] = {
				{ "", "Shelves of glowing jars line the hall like library books." },
				{ "Herbalist|Guard", "These ones are full." },
				{ "Morrow", "My collection. Leftovers. Little moments." },
				{ "Guard", "You took them from people." },
				{ "Morrow", "I <i>borrowed</i> them. I was going to... I was going to give them back. After." },
			},
			[3] = {
				{ "", "Every wall is covered in maps: of Wending, and of places that can't exist." },
				with("FrostKnight", { { "FrostKnight", "That's Hask. That's <i>my</i> harbor. Who drew this?" } }),
				with("IceFisher", { { "IceFisher", "Every hole on the ice is marked. Even mine." } }),
				without({ "FrostKnight", "IceFisher" }, { { "Guard", "That's the Frozen Harbor. And... the Ninth Gate? That's <i>my</i> city." } }),
				{ "Morrow", "I don't know who drew them. Someone with very good handwriting." },
			},
			[4] = {
				{ "", "A family portrait: a tall man with goggles, a small boy holding a big watch, and a woman whose face has been painted over with a grey smear." },
				with("Riftwalker", {
					{ "", "Riftwalker stops in front of it. They reach up and touch the grey smear. They say nothing at all." },
				}, {
					{ "", "The portrait's dress glows faintly: a pattern of stars and map lines." },
				}),
				{ "Guard", "Who painted over her?" },
				{ "Morrow", "I did. <i>(confused)</i> I think I did. I don't remember why." },
			},
			[5] = {
				{ "Morrow", "Tea! Before the big finish. Tradition." },
				with("Brewer", {
					{ "Brewer", "Is this a dream? Am I dreaming tea?" },
					{ "Morrow", "Yes. Drink your dream tea." },
				}),
				with("Baker", {
					{ "Baker", "These biscuits are stale." },
					{ "Morrow", "They're <i>vintage</i>." },
				}),
				without({ "Brewer", "Baker" }, {
					{ "Guard", "You're stalling." },
					{ "Morrow", "I'm <i>hosting</i>. Totally different." },
				}),
			},
			[6] = {
				{ "", "A writing desk piled with letters. On top, a bundle tied with string, addressed in purple ink." },
				with("Alchemist", {
					{ "Alchemist", "My ink. My handwriting." },
					{ "Alchemist", "I wrote to this man for a year. I told him to stop." },
					{ "Morrow", "You... wrote to me?" },
					{ "Alchemist", "You don't remember. I didn't think you would." },
				}, {
					{ "Guard", "<i>(reading the top letter)</i> \"Whatever you are doing, stop. Something on this side is listening.\"" },
					{ "Morrow", "<i>(snatching it)</i> That's private." },
				}),
			},
			[7] = {
				{ "", "At the very back, chained to the floor, is one jar as tall as a door." },
				{ "Guard", "That's the big jar." },
				{ "Morrow", "Don't. Touch. It." },
				{ "Guard", "What's in it?" },
				{ "Morrow", "...Something I didn't want." },
			},
			[8] = {
				{ "", "The big jar cracks by itself. Grey light pours out and pulls itself into a shape." },
				{ "The Memory", "<i>\"Just one more turn of the key.\"</i>" },
				{ "The Memory", "<i>\"She'll understand. They're coming to see it tonight. One more turn.\"</i>" },
				{ "", "It flees up the stairs, toward the Rift." },
				{ "", "Morrow has gone white. He sits down on the cellar steps." },
			},
			[9] = {
				{ "", "The heroes find Morrow sitting among broken jars, holding the small empty jar, the one with the handprint." },
				{ "Morrow", "That thing is a memory. Mine." },
				{ "Morrow", "I cut it out of my head a long time ago. I put it in a jar so I'd never have to look at it." },
				{ "Morrow", "I remember now. A little." },
				{ "Morrow", "There was a door. I built it. She asked me to wait." },
				{ "Morrow", "I didn't wait. I wanted everyone to see what I'd made." },
				{ "Morrow", "It wasn't something that happened to me." },
				{ "Morrow", "I did it." },
				{ "", "A long quiet." },
				with("Duelist", { { "Duelist", "Say the rest." } }, { { "Guard", "And?" } }),
				{ "Morrow", "...I'm sorry." },
				{ "Guard", "Then stop hiding. Come on. Let's finish it." },
				{ "Morrow", "...Right. Right. Yes. <i>(sniff)</i> Somebody grab the tea." },
			},
			[10] = {
				{ "Morrow", "That's the First Mistake." },
				{ "Morrow", "The first thing I ever made out of a moment. And the worst." },
				{ "Morrow", "It copies everything. Every trick you do, it learns." },
				{ "Guard", "Then we don't do the same trick twice." },
				{ "Morrow", "...Look at you, learning. <i>(quietly)</i> Look at all of you." },
			},
		},
		after = {
			[10] = {
				{ "", "The First Mistake shatters. Its grey light turns gold and flies straight into Morrow's chest." },
				{ "", "Then the Rift, full at last, opens all the way." },
				{ look = "sky" },
				{ "", "The sky becomes a door. Behind it, a giant figure in a long coat, with a cracked goggle as big as a moon." },
				-- Always "???". The name is saved for later.
				{ "???", "<i>Hello, yesterday.</i>" },
				{ "???", "<i>Thank you for winding me.</i>" },
				{ "Morrow", "...Oh." },
				{ "Morrow", "...I may have made a slightly bigger mess." },
				{ part = true },
				{ look = "sky" },
				{ "", "A huge hand of clocks reaches down through the door." },
				{ look = "frozen" },
				{ "", "Then everything stops." },
				{ "", "A small boy appears, holding a giant broken pocket watch. Its hands are shaking." },
				{ "The boy", "<i>Not yet.</i>" },
				{ "", "Morrow turns around. He sees the boy. He knows him. He drops to his knees." },
				{ "Morrow", "...Tobin?" },
				{ "The boy", "<i>I can't hold it forever.</i>" },
				{ look = "white" },
				{ "", "A watch ticks. Sixty-one times." },
				{ bell = { 2, 1, 2 } },
				{ "", "More chapters coming soon." },
			},
		},
	},
}

local Story = { chapters = CHAPTERS }

-- Chapter and stage number of a campaign stage: "3-10 Boss" is 3, 10.
local function locate(index: number): (Chapter?, number)
	local stage = Campaign[index]
	local chapter, number = string.match(if stage then stage.name else "", "^(%d+)%-(%d+)")
	return CHAPTERS[tonumber(chapter) or 0], tonumber(number) or 0
end

function Story.place(chapter: number): string?
	local found = CHAPTERS[chapter]
	return if found then found.place else nil
end

-- "3-10  Edge of the Ice"
function Story.stageTitle(index: number): string
	local chapter, number = locate(index)
	local name = chapter and chapter.stages[number]
	local code = string.match(Campaign[index].name, "^%d+%-%d+") or Campaign[index].name
	return if name then code .. "  " .. name else "Stage " .. Campaign[index].name
end

-- What this chapter calls its boss, or nil to keep the enemy's own name.
function Story.bossName(index: number): string?
	local chapter = locate(index)
	return if chapter then chapter.boss else nil
end

-- The lines of a scene for this team, with every choice between heroes already made.
-- when is "before" or "after". Returns nil if the stage has no such scene.
function Story.scene(index: number, when: string, team: any): Scene?
	local chapter, number = locate(index)
	local scene: Scene? = if chapter then (chapter :: any)[when][number] else nil
	if not scene then
		return nil
	end
	-- An empty or partial team is fine: the Guard lines fill in.
	local front, back = (team and team.Front) or {}, (team and team.Back) or {}
	local function has(hero: string): boolean
		return table.find(front, hero) ~= nil or table.find(back, hero) ~= nil
	end
	local result: Scene = {}
	local function add(beats: Scene)
		for _, beat in beats do
			if beat.has then
				local found = false
				for _, hero in beat.has do
					found = found or has(hero)
				end
				add(if found then beat.beats else beat.otherwise or {})
			elseif beat[1] then
				local options = string.split(beat[1], "|")
				local who = options[#options]
				for _, hero in options do
					if has(hero) then
						who = hero
						break
					end
				end
				table.insert(result, { who, beat[2] })
			else
				table.insert(result, beat)
			end
		end
	end
	add(scene)
	return if #result > 0 then result else nil
end

return Story
