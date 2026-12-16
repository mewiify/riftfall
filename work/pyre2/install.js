const fs=require('fs'),root=process.argv[2]+'/'
function change(s,a,b){if(!s.includes(a))throw Error('Review edit '+a);return s.replace(a,b)}
for(let n of fs.readdirSync('original/PyreArt'))if(!fs.readFileSync(root+'PyreArt/'+n).equals(fs.readFileSync('original/PyreArt/'+n)))throw Error('live art changed')
let battle=fs.readFileSync(root+'BattleUI.client.luau','utf8')
let show=fs.readFileSync(root+'PyreShowcase.luau','utf8')
battle=change(battle,'if card.art == Guard then',`if card.art == Art then
					card.actor.play(move, speed)
				elseif card.art == Guard then`)
battle=change(battle,'local big = move == "Volley" or move == "Flare" or move == "Detonate"', 'local big = move == "Volley"')
battle=change(battle,'if source and event.source == source and cards[source].art == Guard and move == "Attack" then',`if source and event.source == source and (cards[source].art == Art or (cards[source].art == Guard and move == "Attack")) then`)
battle=change(battle,'-- The target recoils when the shield connects.',`-- Match the reaction to the actual impact, even at double speed.
					local cue = if cards[source].art == Art then Art.impact(move) else Guard.attackCue`)
battle=change(battle,'task.delay(Guard.attackCue/hitSpeed','task.delay(cue/hitSpeed')
show=change(show,'play(if guardian or guard then ability.id','play(if guardian or guard or Art == Pyre then ability.id')
show=change(show,'if guard and clip == "Protect" then',`if Art == Pyre and (clip == "Flare" or clip == "Detonate") then
				Pyre.cast(stage,stage,stage,clip,1)
			end
			if guard and clip == "Protect" then`)
fs.cpSync('PyreArt',root+'PyreArt',{recursive:true})
fs.writeFileSync(root+'BattleUI.client.luau',battle)
fs.writeFileSync(root+'PyreShowcase.luau',show)
