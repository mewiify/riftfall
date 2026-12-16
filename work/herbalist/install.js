const fs=require('fs'),path=require('path'),root=process.argv[2],file=n=>path.join(root,n+'.luau'),read=n=>fs.readFileSync(file(n),'utf8').replaceAll('\r\n','\n')
let a=read("StokerArt/init").replaceAll("Stoker","Herbalist").replaceAll('1024','960').replaceAll('Empowered','Regen').replaceAll("Arm-cast","Arm-rest").replaceAll('view.Name == "Arm-rest"','view.Name == "Arm-grip"').replaceAll('view.Name ~= "Arm-rest"','view.Name ~= "Arm-grip"').replace("hair and apron","hair and collar").replace("412,y=215,size=614","450,y=222,size=596").replace("1 coal, 2 fireball, 3 flame","1 dew, 2 Regen, 3 ivy").replace("view.Visible = pose ~= nil","view.Visible = pose ~= nil").replace("view.Size = UDim2.fromScale(width /","view.Visible = width > 0.5\n\t\t\tview.Size = UDim2.fromScale(width /")
a=a.replace('local powered = move == "Regen"',`if move == "Regen" then
		Art.regen(field,dest,speed,releases.Regen)
		return releases.Regen/speed
	end`).replace('*(if powered then 1.32 else .85)','*.95').replace('(if powered then .20 else .04)','.05').replace('(if powered then .26 else .18)','.22').replace("if powered then 2 else 1","1").replace("if powered then 0 else size*1.2","size*.82")
a=a.replace('function Art.cast',`-- The server supplies the recipient. A leaf rises on that card, including self Regen.
function Art.regen(field,dest,speed,cue)
	if not ok then return end
	task.delay((cue or Art.impact("Attack"))/speed,function()
		if not field.Parent or not dest.Parent then return end
		local center = dest.AbsolutePosition + dest.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.min(118,dest.AbsoluteSize.Y*.87)
		if dest == field then
			center = Vector2.new(field.AbsoluteSize.X*.84, field.AbsoluteSize.Y*.6)
			size = field.AbsoluteSize.Y*.19
		end
		for i = 1,2 do
			local view = Art.icon(field,if i == 1 then 3 else 2)
			local edge = if i == 1 then size*1.37 else size*.56
			view.ZIndex = 14+i
			view.Position = UDim2.fromOffset(center.X,center.Y+size*.24)
			view.Size = UDim2.fromOffset(edge*.45,edge*.45)
			view.Rotation = if i == 1 then -60 else 0
			tween:Create(view,TweenInfo.new(.32/speed,Enum.EasingStyle.Quad),{
				Size=UDim2.fromOffset(edge,edge), Rotation=if i == 1 then 35 else 0,
				Position=UDim2.fromOffset(center.X,center.Y-size*(if i == 1 then .14 else .44))
			}):Play()
			tween:Create(view,TweenInfo.new(.2/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.20/speed),{ImageTransparency=1}):Play()
			game:GetService("Debris"):AddItem(view,.43/speed)
		end
	end)
end

function Art.cast`)
fs.writeFileSync('HerbalistArt/init.luau',a)
const changes={}
for(let name of ['BattleUI.client','PyreShowcase','HubUI.client']){
let s=read(name)
if(s.includes('HerbalistArt'))throw Error('Already installed')
function edit(from,to){if(!s.includes(from))throw Error('Missing '+from);s=s.replaceAll(from,to)}
edit('local Stoker =','local Herbalist = require(script.Parent:WaitForChild("HerbalistArt"))\nlocal Stoker =')
if(name!=='PyreShowcase')edit('Guard = Guard}', 'Guard = Guard, Herbalist = Herbalist}')
if(name==='BattleUI.client'){
edit('Stoker and Guard use','Stoker, Herbalist and Guard use')
edit('cards[source].art == Stoker','cards[source].art == Stoker or cards[source].art == Herbalist')
edit('if (move == "Protect" and event.type == "shieldGain")',`if cards[source].art == Herbalist and event.type == "regenGain" then
				Herbalist.regen(battlefield, cards[event.target].body, speed)
			elseif (move == "Protect" and event.type == "shieldGain")`)
}else if(name==='HubUI.client'){
edit('Color3.fromRGB(87,69,118)}','Color3.fromRGB(87,69,118), Color3.fromRGB(61,101,68)}')
edit('"Stoker","Guard"}','"Stoker","Guard","Herbalist"}')
edit('.482+(i-1)*.066,.8), Size = UDim2.fromScale(.063,.15)', '.482+(i-1)*.053,.8), Size = UDim2.fromScale(if i == 6 then .065 else .050,.15)')
}else{
edit('local furnace =','local herb = hero.id == "Herbalist"\n\tlocal furnace =')
edit('if guard then Guard elseif furnace','if herb then Herbalist elseif guard then Guard elseif furnace')
edit('if guard then "RIFTFALL','if herb then "RIFTFALL     /     COMMON     /     SUPPORT" elseif guard then "RIFTFALL')
edit('if furnace and (clip','if herb and (clip == "Attack" or clip == "Regen") then Herbalist.cast(stage,stage,stage,clip,1) end\n\t\t\tif furnace and (clip')
let col=s.slice(s.indexOf('\n\telseif furnace then\n'),s.indexOf('\n\telseif scout then\n'))
if(!col.startsWith('\n\telseif furnace'))throw Error(col)
edit(col,col.replace('furnace','herb').replace('Empowered','Regen').replace('Coal toss','Dew strike').replace('Double damage','Regen').replace('Automatic against Burning enemies','On attack, heals the weakest ally over time')+col)
}
changes[name]=s
}
if(!fs.existsSync(path.join(root,'HerbalistArt')))fs.cpSync('HerbalistArt',path.join(root,'HerbalistArt'),{recursive:true});else throw Error('already installed art')
for(let [n,s] of Object.entries(changes))fs.writeFileSync(file(n),s)

