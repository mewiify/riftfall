const fs=require('fs')
const req='local FrostKnight = require(script.Parent:WaitForChild("FrostKnightArt"))\n'
for(let base of ['before','modern']){
fs.mkdirSync(base+'Out',{recursive:true})
for(let k of ['BattleUI.client','HubUI.client','PyreShowcase','HubView','SummonResults']){
 let f=k+'.luau',s=fs.readFileSync(base+'/'+f,'utf8')
 function sub(a,b){if(!s.includes(a))throw Error(f+': '+a);s=s.replace(a,b)}
 if(['HubView','SummonResults'].includes(k)){
 sub('local UIKit =',req+'local UIKit =')
 if(k==='HubView'){
 sub('local function icon(p,key,x,y,s)',`local function icon(p,key,x,y,s)
 local which=({GlacierCut=1,IceArmor=2,FrostStance=3})[key]
 if which and FrostKnight.ready then
  local o=FrostKnight.icon(p,which)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end`)
 sub('icon(p,Heroes[id].passive.id,w*.15,h*.23,w*.7)',`if id=="FrostKnight" and FrostKnight.ready then
   local holder=frame(p,"FrostHero",0,h*.07,w,h*.75)
   holder.ZIndex=2
   FrostKnight.actor(holder,1.13,true)
  else
   icon(p,Heroes[id].passive.id,w*.15,h*.23,w*.7)
  end`)
 sub('icon(b,d.passive.id,22,7,85)',`if id=="FrostKnight" and FrostKnight.ready then
      local holder=frame(b,"FrostFace",22,7,85,85)
      holder.ZIndex=2
      FrostKnight.icon(holder,0)
     else icon(b,d.passive.id,22,7,85) end`)
 sub('if index.Rects["Card"..id] then','if index.Rects["Card"..id] or (id=="FrostKnight" and FrostKnight.ready) then')
 }else{
 sub('UIKit.icon(if UIKit.hasIcon(passive)',`if id=="FrostKnight" and FrostKnight.ready then
   local portrait=make("Frame",holder,"FrostKnight",4,{Position=UDim2.fromOffset(0,112),Size=UDim2.fromOffset(134,161),BackgroundTransparency=1})
   FrostKnight.actor(portrait,1.14,true)
  else
  UIKit.icon(if UIKit.hasIcon(passive)`)
 sub('local title = label(holder,def.name','end\n\t\tlocal title = label(holder,def.name')
 }
 }else{
 sub('local Alchemist =',req+'local Alchemist =')
 if(k!=='PyreShowcase')sub('Alchemist = Alchemist','FrostKnight = FrostKnight, Alchemist = Alchemist')
 if(k==='BattleUI.client'){
 sub('Alchemist, Grunt','Alchemist, Frost Knight, Grunt')
 sub('elseif card.art == Alchemist then',`elseif card.art == FrostKnight then
					move = if move == "Glacier Cut" then "GlacierCut" elseif move == "Ice Armor" then "IceArmor" else move
					card.actor.play(move,speed)
					if move == "IceArmor" then
						impact = FrostKnight.cast(battlefield,card.body,card.body,move,speed)
					end
				elseif card.art == Alchemist then`)
 s=s.replaceAll('cards[source].art == Grunt','cards[source].art == FrostKnight or cards[source].art == Grunt')
 }else if(k==='HubUI.client'){
 sub('Color3.fromRGB(106,58,119)}','Color3.fromRGB(106,58,119), Color3.fromRGB(51,91,151)}')
 sub('"Sniper","Alchemist"} do','"Sniper","Alchemist","FrostKnight"} do')
 sub('Text = id, ZIndex = 6','Text = if id=="FrostKnight" then "Frost Knight" else id, ZIndex = 6')
 sub('.46+((i-1)%5)*.078,.8+math.floor((i-1)/5)*.08), Size = UDim2.fromScale(.075,.073)', '.46+((i-1)%6)*.065,.8+math.floor((i-1)/6)*.08), Size = UDim2.fromScale(.062,.073)')
 }else{
 sub('local alchemist =','local frost = hero.id == "FrostKnight"\n\tlocal alchemist =')
 sub('local Art = if alchemist','local Art = if frost then FrostKnight elseif alchemist')
 sub('.99,.06,if alchemist','.99,.06,if frost then "RIFTFALL     /     LEGENDARY     /     EITHER ROW" elseif alchemist')
 sub('if alchemist or sniper','if frost or alchemist or sniper')
 sub('Art.actor(stage,1.08)','Art.actor(stage,if frost then .9 else 1.08)')
 sub('local passive = label(right,0,.205,1,.09,',`if frost then
		local box = add(right,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.01,.195),Size=UDim2.fromScale(.1,.11)}))
		Art.icon(box,3)
	end
	local passive = label(right,if frost then .125 else 0,.205,if frost then .87 else 1,.09,`)
 }
 }
 fs.writeFileSync(base+'Out/'+f,s)
}}

