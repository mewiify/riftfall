const fs=require("fs"),read=n=>fs.readFileSync('../pyre2/'+n+'.js','utf8'),write=(n,s)=>fs.writeFileSync(n+'.js',s)
const swap=s=>s.replaceAll('Pyre','Warden').replaceAll('Flare','Taunt').replaceAll('Detonate','Bulwark')
write('icons',swap(read('icons')).replace("'Palm'","'Shield'").replace("'Projectile'","'Impact'"))
write('bakeRig',swap(read('bakeRig')).replace('function scene(){',`const extra=rig.raised
art.Raised={...extra,name:'Raised',file:'pack/Rig/'+extra.file}
function scene(){`))
write('board',swap(read('board')).replaceAll('Fireball','Shield bash').replaceAll('Projectile','Impact').replaceAll('Legendary fire mage','Epic guardian').replace('Legendary','Epic').replace('FIRE MAGE','GUARDIAN').replaceAll('#f9e7d8','#e1e9f1').replaceAll('#a33b28','#365d75').replaceAll('#f6e4d4','#dee9ee').replaceAll('#362332','#202438').replace('78px Display','66px Display').replace('140,\'Display\'','126,\'Display\'').replace("'Hair-back','Costume','Head','Hair-front','Crown'","'Hair','Head','Helmet'").replace('left:376,top:0,width:685,height:685','left:332,top:0,width:776,height:776').replace('231+18*t,139,68,68','262,131,92,92').replace('let w=75+t*10','let w=n===2?90+t*3:167+t*6').replace('n===2?271:292','n===2?66:201').replace('n===2?95:167','n===2?79:189'))
const src=fs.readFileSync('original/WardenArt/init.luau','utf8'),p=fs.readFileSync('../pyre2/PyreArt/init.luau','utf8')
let player=src.slice(0,src.indexOf('local motion = require')).replace(/local PORTRAIT = .*/,'local PORTRAIT = {x=390,y=176,size=666}')
+swap(p.slice(p.indexOf('local motion = require'),p.indexOf('-- One-based sheet'))).replace('if name == "Ability" then name = "Taunt" end','').replace('local nextPose = following[i] or pose',`local nextPose = following[i] or pose
			-- Both fist drawings pivot on the same shoulder. Change drawings without resizing the sleeve.
			if (pose[1] == "Raised") ~= (nextPose[1] == "Raised") then nextPose = pose end`).replace('if weight < 1 and from then','if weight < 1 and from and (from[6] == (pose[1] == "Raised")) then').replace('view.Size.Y.Scale}', 'view.Size.Y.Scale, view.ImageRectOffset == Vector2.new(motion.regions.Raised[1],motion.regions.Raised[2])}')
player+=`Art.attackCue = seconds.Attack*7/16
local cues = {Attack=Art.attackCue, Taunt=seconds.Taunt*8/16, Bulwark=seconds.Bulwark*8/16}
function Art.cast(field,src,dest,move,speed)
	if not ok then return 0 end
	local badge = if move=="Taunt" then 1 elseif move=="Bulwark" then 2 else 3
	local delayTime = (cues[move] or Art.attackCue)/speed
	task.delay(delayTime,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local part = if badge==2 then src:FindFirstChild("Shield",true) elseif badge==1 then src:FindFirstChild("Arm-fist",true) else nil
		local anchor = part or dest
		local pos = anchor.AbsolutePosition + anchor.AbsoluteSize*.5 - field.AbsolutePosition
		local size = math.clamp(dest.AbsoluteSize.Y,32,108)
		if badge==1 then
			size = if part then part.AbsoluteSize.Y*.84 else size
			pos += Vector2.new(-.32*size,-.74*size)
		elseif badge==2 and part then
			size = part.AbsoluteSize.Y*1.32
		end
		local v=Art.icon(field,badge)
		v.ZIndex=14
		v.Position=UDim2.fromOffset(pos.X,pos.Y)
		v.Size=UDim2.fromOffset(size*.4,size*.4)
		local grow=tween:Create(v,TweenInfo.new(.12/speed,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(size,size)})
		grow.Completed:Once(function()
			if not v.Parent then return end
			local rise = if badge==1 then .28*size else 0
			local rotate = if badge==2 then 35 else 0
			tween:Create(v,TweenInfo.new(.28/speed),{Position=UDim2.fromOffset(pos.X,pos.Y-rise),Size=UDim2.fromOffset(size*1.16,size*1.16),Rotation=rotate,ImageTransparency=1}):Play()
		end)
		game:GetService("Debris"):AddItem(v,.47/speed)
		grow:Play()
	end)
	return delayTime
end
return Art
`
fs.writeFileSync('WardenArt/init.luau',player.replace(/^\t+$/gm,''))
