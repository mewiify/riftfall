const fs=require('fs'),root=process.argv[2]+'/'
const replace=(s,from,to)=>{if(!s.includes(from))throw Error('Review '+from);return s.replace(from,to)}
const read=f=>fs.readFileSync(root+f+'.luau','utf8')
let b=read('BattleUI.client'),s=read('PyreShowcase')
b=replace(b,'(cards[source].art == Art or ((cards[source].art == Guard','(cards[source].art == Art or cards[source].art == Tracker or ((cards[source].art == Guard')
b=replace(b,'if cards[source].art == Art then Art.impact(move) else cards[source].art.attackCue','if cards[source].art == Art or cards[source].art == Tracker then cards[source].art.impact(move) else cards[source].art.attackCue')
s=replace(s,'if guardian and (clip == "Taunt"',`if scout and (clip == "Attack" or clip == "Ability") then
				Tracker.cast(stage,stage,stage,if clip == "Ability" then "Volley" else "Attack",1)
			end
			if guardian and (clip == "Taunt"`)
for(let name of fs.readdirSync(root+'TrackerArt')){
if(!fs.readFileSync('original/TrackerArt/'+name).equals(fs.readFileSync(root+'TrackerArt/'+name)))throw Error('Review concurrent edit')
if(!fs.existsSync('TrackerArt/'+name))throw Error('Review unused modules')
}
for(let file of ['BattleUI.client.luau','PyreShowcase.luau'])fs.copyFileSync(root+file,'original/'+file)
fs.cpSync('TrackerArt',root+'TrackerArt',{recursive:true})
fs.writeFileSync(root+'BattleUI.client.luau',b);fs.writeFileSync(root+'PyreShowcase.luau',s)
let test=fs.readFileSync('../ward2Test.js','utf8').replaceAll('Warden','Tracker').replace('"PyreArt","TrackerArt"','"PyreArt","WardenArt"').replace("icon.Helmet","icon.Hood").replace('frame.Tracker.Shield','frame.Tracker.Flute').replace('==11','==13').replace('"Taunt","Bulwark"','"Ability"').replace('"Taunt","Bulwark"','"Volley"').replace('pane:FindFirstChild("Taunt",true) and pane:FindFirstChild("Bulwark",true)','pane:FindFirstChild("Volley",true)')
fs.writeFileSync('../tracker3Test.js',test)

