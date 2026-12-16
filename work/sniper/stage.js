const fs=require("fs")
for(let key of ["BattleUI.client","PyreShowcase","HubUI.client"]){
const path=key+".luau"
let s=fs.readFileSync("before/"+path,"utf8")
function sub(a,b){
 if(!s.includes(a))throw Error(a)
 s=s.replace(a,b)
}
sub("local Skater =", 'local Sniper = require(script.Parent:WaitForChild("SniperArt"))\nlocal Skater =')
if(key!=="PyreShowcase")sub('Skater = Skater}', 'Skater = Skater, Sniper = Sniper}')
if(key==="BattleUI.client"){
sub("Brawler, Skater and Guard","Brawler, Skater, Sniper and Guard")
sub("elseif card.art == Skater then",`elseif card.art == Sniper then
					move = if move == "Line Up" then "LineUp" elseif move == "Long Shot" then "LongShot" else move
					card.actor.play(move, speed)
				elseif card.art == Skater then`)
sub("cards[source].art == Skater or ((", "cards[source].art == Skater or cards[source].art == Sniper or ((")
sub("cards[source].art == Skater then cards[source].art.impact", "cards[source].art == Skater or cards[source].art == Sniper then cards[source].art.impact")
}else if(key==="HubUI.client"){
sub("Color3.fromRGB(49,81,130)}","Color3.fromRGB(49,81,130), Color3.fromRGB(69,67,112)}")
sub('"Brawler","Skater"} do','"Brawler","Skater","Sniper"} do')
sub(".46+(i-1)*.047+(if i >= 7 then .009 else 0)+(if i == 8 then .005 else 0),.8), Size = UDim2.fromScale(if i == 6 then .053 elseif i == 7 then .049 else .044,.15)",".459+(i-1)*.042+(if i >= 7 then .010 else 0)+(if i >= 8 then .005 else 0),.8), Size = UDim2.fromScale(if i == 6 then .049 elseif i == 7 then .044 else .039,.15)")
}else{
sub('local scout =','local sniper = hero.id == "Sniper"\n\tlocal scout =')
sub('local Art = if skater','local Art = if sniper then Sniper elseif skater')
sub('if scout and (clip', 'if sniper and clip ~= "Hit" then Sniper.cast(stage,stage,stage,clip,1) end\n\t\t\tif scout and (clip')
sub('.99,.06,if skater','.99,.06,if sniper then "RIFTFALL     /     EPIC     /     BACK ROW" elseif skater')
sub('if guardian or guard or Art == Pyre','if sniper or guardian or guard or Art == Pyre')
}
fs.writeFileSync(path,s)
}

