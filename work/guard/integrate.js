const fs=require('fs'),root=process.argv[2]+'/',read=n=>fs.readFileSync(root+n+'.luau','utf8')
const edit=(s,from,to)=>{if(!s.includes(from))throw Error('No match: '+from);return s.replace(from,to)}
let a=read('StokerArt/init').replaceAll('Stoker','Guard').replaceAll('Empowered','Protect').replace('0.67','0.72').replace('0.86','0.96').replace('Hit = 0.4 ','Hit = 0.48 ').replace(/local PORTRAIT = .*/,'local PORTRAIT = {x=424,y=201,size=558}').replace(/local PORTRAIT_LAYERS = .*/,'local PORTRAIT_LAYERS = {["Hair-back"]=true, Head=true, ["Hair-front"]=true, Costume=true, ["Arm-fist"]=true, ["Arm-shield"]=true, Shield=true}').replace('head, hair and apron','head, hair and collar').replace('1 coal, 2 fireball, 3 flame','1 Protect, 2 impact, 3 kite shield').replace(/\t+-- Switch the whole arm.*\n.*Throw.*\n/,'')
a=a.slice(0,a.indexOf('function Art.cast'))+`-- Place the effect on the actual recipient from the server's shieldGain or damage event.
function Art.cast(field,src,dest,move,speed)
	local protect = move == "Protect"
	local cue = (if protect then seconds.Protect*8/16 else seconds.Attack*7/16) / speed
	task.delay(cue,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local finish = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,30,180)*(if protect then 1.35 else .9)
		local v = Art.icon(field,if protect then 1 else 2)
		v.ZIndex = 14
		v.Position = UDim2.fromOffset(finish.X,finish.Y)
		v.Size = UDim2.fromOffset(size*.55,size*.55)
		local duration = if protect then .52 else .28
		tween:Create(v,TweenInfo.new(.125/speed,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(size,size)}):Play()
		task.delay(.13/speed,function()
			if not v.Parent then return end
			local goal = size*(if protect then 1.12 else 1.38)
			tween:Create(v,TweenInfo.new((duration-.13)/speed),{ImageTransparency=1,Size=UDim2.fromOffset(goal,goal)}):Play()
		end)
		game:GetService("Debris"):AddItem(v,(duration+.04)/speed)
	end)
	return cue
end
return Art
`
fs.writeFileSync('GuardArt/init.luau',a)
const updates={}
for(let n of ['HubUI.client','BattleUI.client','PyreShowcase']){
let s=read(n)
if(s.includes('GuardArt'))throw Error('Already installed')
s=edit(s,'local Stoker = require','local Guard = require(script.Parent:WaitForChild("GuardArt"))\nlocal Stoker = require')
if(n!=='PyreShowcase')s=edit(s,'Stoker = Stoker}', 'Stoker = Stoker, Guard = Guard}')
if(n==='HubUI.client'){
s=edit(s,'Color3.fromRGB(149,72,34)}','Color3.fromRGB(149,72,34), Color3.fromRGB(87,69,118)}')
s=edit(s,'"Warden","Stoker"','"Warden","Stoker","Guard"')
s=edit(s,'.487+(i-1)*.081,.8), Size = UDim2.fromScale(.077,.15)', '.482+(i-1)*.066,.8), Size = UDim2.fromScale(.063,.15)')
}else if(n==='BattleUI.client'){
s=edit(s,'Warden and Stoker use','Warden, Stoker and Guard use')
s=edit(s,'if card.art == Stoker then',`if card.art == Guard then
					card.actor.play(move, speed)
				elseif card.art == Stoker then`)
s=edit(s,'if target and target.actor then target.actor.play("Hit",speed) end',`if target and target.actor then
				if source and event.source == source and cards[source].art == Guard and move == "Attack" then
					-- The target recoils when the shield connects.
					local hitSpeed = speed
					task.delay(Guard.attackCue/hitSpeed,function()
						if cards[event.target] == target and target.body.Parent then target.actor.play("Hit",hitSpeed) end
					end)
				else
					target.actor.play("Hit",speed)
				end
			end`)
s=edit(s,'if (move == "Flare" and event.type == "burnApplied")',`if (move == "Protect" and event.type == "shieldGain")
				or (move == "Flare" and event.type == "burnApplied")`)
}else{
s=edit(s,'local furnace =','local guard = hero.id == "Guard"\n\tlocal furnace =')
s=edit(s,'local Art = if furnace','local Art = if guard then Guard elseif furnace')
s=edit(s,'if furnace then "RIFTFALL','if guard then "RIFTFALL     /     COMMON     /     FRONTLINE" elseif furnace then "RIFTFALL')
s=edit(s,'if guardian then ability.id','if guardian or guard then ability.id')
s=edit(s,'if actor then actor.play(clip,1) end',`if actor then
			actor.play(clip,1)
			if guard and clip == "Protect" then Guard.cast(stage,stage,stage,clip,1) end
		end`)
s=edit(s,'if furnace then\n\t\tfor i,clip',`if guard then
		local row = btn(right,0,.49,1,.14,"",plum)
		row.Name = "ShieldBash"
		local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.016,.06),Size=UDim2.fromScale(.14,.88)}))
		Guard.icon(box,3)
		label(row,.18,.06,.78,.39,"Shield bash",19,gold)
		label(row,.18,.45,.79,.5,"Normal attack",16,ivory)
		row.Activated:Connect(function() play("Attack") end)
	elseif furnace then
		for i,clip`)
}
updates[n]=s
}
a=edit(a,'-- Place the effect','Art.attackCue = seconds.Attack*7/16\n\n-- Place the effect').replace('else seconds.Attack*7/16','else Art.attackCue')
fs.writeFileSync('GuardArt/init.luau',a)
fs.cpSync('GuardArt',root+'GuardArt',{recursive:true})
for(let [n,s] of Object.entries(updates))fs.writeFileSync(root+n+'.luau',s)
