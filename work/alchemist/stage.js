const fs=require("fs")
for(let key of ["BattleUI.client","PyreShowcase","HubUI.client"]){
const path=key+".luau"
let s=fs.readFileSync("before/"+path,"utf8")
function sub(a,b){
 if(!s.includes(a))throw Error(a)
 s=s.replace(a,b)
}
sub("local Sniper =", 'local Alchemist = require(script.Parent:WaitForChild("AlchemistArt"))\nlocal Sniper =')
if(key!=="PyreShowcase")sub('Sniper = Sniper}', 'Sniper = Sniper, Alchemist = Alchemist}')
if(key==="BattleUI.client"){
sub("Skater, Sniper and Guard","Skater, Sniper, Alchemist and Guard")
sub("elseif card.art == Sniper then",`elseif card.art == Alchemist then
					move = if move == "Toxic Cloud" then "ToxicCloud" else move
					card.actor.play(move, speed)
				elseif card.art == Sniper then`)
sub("cards[source].art == Sniper or ((", "cards[source].art == Sniper or cards[source].art == Alchemist or ((")
sub("cards[source].art == Sniper then cards[source].art.impact", "cards[source].art == Sniper or cards[source].art == Alchemist then cards[source].art.impact")
sub('if cards[source].art == Skater and event.type == "chillApplied"',`if cards[source].art == Alchemist and move == "Catalyst" and event.type == "heal" and (event.amount or 0) > 0 then
				Alchemist.heal(battlefield,cards[event.target].body,speed)
			elseif cards[source].art == Skater and event.type == "chillApplied"`)
}else if(key==="HubUI.client"){
sub("Color3.fromRGB(69,67,112)}","Color3.fromRGB(69,67,112), Color3.fromRGB(106,58,119)}")
sub('"Sniper"} do','"Sniper","Alchemist"} do')
sub(".459+(i-1)*.042+(if i >= 7 then .010 else 0)+(if i >= 8 then .005 else 0),.8), Size = UDim2.fromScale(if i == 6 then .049 elseif i == 7 then .044 else .039,.15)",".46+((i-1)%5)*.078,.8+math.floor((i-1)/5)*.08), Size = UDim2.fromScale(.075,.073)")
}else{
sub('local scout =','local alchemist = hero.id == "Alchemist"\n\tlocal scout =')
sub('local Art = if sniper','local Art = if alchemist then Alchemist elseif sniper')
sub('if scout and (clip', 'if alchemist and clip ~= "Hit" then Alchemist.cast(stage,stage,stage,clip,1) end\n\t\t\tif scout and (clip')
sub('.99,.06,if sniper','.99,.06,if alchemist then "RIFTFALL     /     LEGENDARY     /     BACK ROW" elseif sniper')
sub('if sniper or guardian or guard or Art == Pyre','if alchemist or sniper or guardian or guard or Art == Pyre')
}
fs.writeFileSync(path,s)
}


