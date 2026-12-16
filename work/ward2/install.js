const fs=require('fs'),root=process.argv[2]+'/'
const replace=(s,from,to)=>{if(!s.includes(from))throw Error('Review '+from);return s.replace(from,to)}
const read=f=>fs.readFileSync(root+f+'.luau','utf8')
let b=read('BattleUI.client'),s=read('PyreShowcase')
b=replace(b,'(cards[source].art == Guard and move == "Attack")','((cards[source].art == Guard or cards[source].art == Warden) and move == "Attack")')
b=replace(b,'then Art.impact(move) else Guard.attackCue','then Art.impact(move) else cards[source].art.attackCue')
s=replace(s,'if guard and clip == "Protect" then',`if guardian and (clip == "Taunt" or clip == "Bulwark") then
				Warden.cast(stage,stage,stage,clip,1)
			end
			if guard and clip == "Protect" then`)
for(let name of fs.readdirSync(root+'WardenArt')){
if(!fs.readFileSync('original/WardenArt/'+name).equals(fs.readFileSync(root+'WardenArt/'+name)))throw Error('Review concurrent edit')
if(!fs.existsSync('WardenArt/'+name))throw Error('Review unused modules')
}
fs.cpSync('WardenArt',root+'WardenArt',{recursive:true})
fs.writeFileSync(root+'BattleUI.client.luau',b);fs.writeFileSync(root+'PyreShowcase.luau',s)
