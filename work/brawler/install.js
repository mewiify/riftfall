const fs=require('fs'),path=require('path'),root=process.argv[2],file=n=>path.join(root,n+'.luau'),read=n=>fs.readFileSync(file(n),'utf8').replaceAll('\r\n','\n')
let a=read("HerbalistArt/init").split('local releases =')[0].replaceAll('Herbalist','Brawler').replaceAll('960','1024').replace('hair and collar','plume and collar').replace('450,y=222,size=596','506,y=239,size=549').replace(/local PORTRAIT_LAYERS = .+/, 'local PORTRAIT_LAYERS = {Plume=true, Head=true, Costume=true, ["Shoulder-left"]=true, ["Shoulder-right"]=true}').replace('1 dew, 2 Regen, 3 ivy','1 punch, 2 fury, 3 slam').replace('Regen = 0.88','Fury = 0.8, Slam = 0.88').replace('or name == "Regen"','or name == "Fury" or name == "Slam"').replaceAll('showingThrow','armPose').replace('local armPose = false','local armPose = "Forearm"').replaceAll('"Arm-grip"','"Forearm"').replace('armPose = pose[1] == "Throw"','armPose = pose[1]').replace('(pose[1] == "Throw") ~= (nextPose[1] == "Throw")','view.Name == "Forearm" and pose[1] ~= nextPose[1]').replace('whole arm at the shoulder without stretching the bent sleeve','fist drawing at the elbow without stretching the wrist')
a+=`-- Visual variants only. StrongWhileHurt scales continuously in BattleEngine.
function Art.variant(hp, maxHp)
	local fraction = math.clamp(hp / math.max(maxHp,1),0,1)
	if fraction <= .50 then return "Slam" end
	if fraction <= .75 then return "Fury" end
	return "Attack"
end

local contact = { Attack = seconds.Attack*7/16, Fury = seconds.Fury*8/16, Slam = seconds.Slam*8/16 }
function Art.impact(move)
	return contact[move] or contact.Attack
end

function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local delay = Art.impact(move)/speed
	task.delay(delay,function()
		if not field.Parent or not src.Parent or not dest.Parent or field == src then return end
		local slam = move == "Slam"
		local center = dest.AbsolutePosition + dest.AbsoluteSize*Vector2.new(.5,if slam then .78 else .48) - field.AbsolutePosition
		local extent = math.clamp(dest.AbsoluteSize.Y,32,140) * (if slam then 1.6 else 1.15)
		local view = Art.icon(field,if slam then 3 elseif move == "Fury" then 2 else 1)
		view.ZIndex = 14
		view.Position = UDim2.fromOffset(center.X,center.Y)
		view.Size = UDim2.fromOffset(extent*.52,extent*.52)
		view.Rotation = if slam then 0 else -48
		tween:Create(view,TweenInfo.new(.24/speed,Enum.EasingStyle.Quad),{
			Rotation = if slam then 0 else 72, Size = UDim2.fromOffset(extent*1.3,extent*1.3)
		}):Play()
		tween:Create(view,TweenInfo.new(.15/speed,Enum.EasingStyle.Linear,Enum.EasingDirection.Out,0,false,.1/speed),{ImageTransparency=1}):Play()
		game:GetService("Debris"):AddItem(view,.29/speed)
	end)
	return delay
end
return Art
`
a=a.replace('function Art.actor',`local pivots = {Forearm={78/216,86/298}, Raise={83/192,298/365}, Punch={88/447,123/248}, SlamFist={106/246,76/490}}
local function offset(w,h,angle,u,v)
	local dx,dy = (u-.5)*w,(v-.5)*h
	local c,s = math.cos(math.rad(angle)),math.sin(math.rad(angle))
	return c*dx-s*dy, s*dx+c*dy
end
local function turn(a,b,t)
	return a + ((b-a+180)%360-180)*t
end

function Art.actor`).replace("local function draw()","local function draw()\n\t\tlocal elbowX,elbowY = 0,0").replace('angle = interpolate(pose','angle = turn(pose').replace('angle = interpolate(from','angle = turn(from').replace('view.Position = UDim2.fromScale(x / 1440',`-- Reattach at the interpolated elbow even when switching drawings mid-frame.
			if view.Name == "Upper" then
				local dx,dy = offset(width,height,angle,56/157,202/225)
				elbowX,elbowY = x+dx,y+dy
			elseif view.Name == "Forearm" then
				local uv = pivots[armPose]
				local dx,dy = offset(width,height,angle,uv[1],uv[2])
				x,y = elbowX-dx,elbowY-dy
			end
			view.Position = UDim2.fromScale(x / 1440`)
fs.writeFileSync('BrawlerArt/init.luau',a)
const changes={}
for(let name of ['BattleUI.client','PyreShowcase','HubUI.client']){
let s=read(name)
if(s.includes('BrawlerArt'))throw Error('Already installed')
function edit(from,to){if(!s.includes(from))throw Error('Missing '+from);s=s.replaceAll(from,to)}
edit('local Herbalist =','local Brawler = require(script.Parent:WaitForChild("BrawlerArt"))\nlocal Herbalist =')
if(name!=='PyreShowcase')edit('Herbalist = Herbalist}', 'Herbalist = Herbalist, Brawler = Brawler}')
if(name==='BattleUI.client'){
edit('Herbalist and Guard use','Herbalist, Brawler and Guard use')
edit('or cards[source].art == Herbalist','or cards[source].art == Herbalist or cards[source].art == Brawler')
edit('elseif card.art == Stoker then',`elseif card.art == Brawler then
					local u = unitById[event.source]
					move = if u then Brawler.variant(u.hp,u.maxHp) else "Attack"
					card.actor.play(move,speed)
				elseif card.art == Stoker then`)
}else if(name==='HubUI.client'){
edit('Color3.fromRGB(61,101,68)}','Color3.fromRGB(61,101,68), Color3.fromRGB(126,57,42)}')
edit('"Guard","Herbalist"}','"Guard","Herbalist","Brawler"}')
edit('editTeamButton.Size = UDim2.fromScale(.15,.15)','editTeamButton.Size = UDim2.fromScale(.125,.15)')
edit('Position = UDim2.fromScale(.482+(i-1)*.053,.8), Size = UDim2.fromScale(if i == 6 then .065 else .050,.15)', 'Position = UDim2.fromScale(.46+(i-1)*.049+(if i == 7 then .008 else 0),.8), Size = UDim2.fromScale(if i == 6 then .054 elseif i == 7 then .05 else .046,.15)')
}else{
edit('local herb =','local brawler = hero.id == "Brawler"\n\tlocal herb =')
edit('if herb then Herbalist elseif guard','if brawler then Brawler elseif herb then Herbalist elseif guard')
edit('if herb then "RIFTFALL','if brawler then "RIFTFALL     /     COMMON     /     FRONTLINE" elseif herb then "RIFTFALL')
edit('\n\telseif herb then\n',`
	elseif brawler then
		local names = {"Punch", "Fury", "Ground slam"}
		local hints = {"Above 75% HP", "Above 50% through 75% HP", "50% HP or less"}
		for i,clip in {"Attack","Fury","Slam"} do
			local row = btn(right,0,.318+(i-1)*.15,1,.135,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.06,.8,.45,names[i],19,gold)
			label(row,.19,.49,.8,.44,"Attack animation   /   "..hints[i],15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif herb then
`)
}
changes[name]=s
}
if(process.argv[3]==='stage') {for(const [n,s] of Object.entries(changes)) fs.writeFileSync(n+'.luau',s);process.exit()}
if(!fs.existsSync(path.join(root,'BrawlerArt')))fs.cpSync('BrawlerArt',path.join(root,'BrawlerArt'),{recursive:true});else throw Error('already installed art')
for(let [n,s] of Object.entries(changes))fs.writeFileSync(file(n),s)

