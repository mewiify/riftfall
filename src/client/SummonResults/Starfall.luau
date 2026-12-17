-- A private 3D set for the local player. No image assets are used during flight.
local RunService=game:GetService("RunService")
local GuiService=game:GetService("GuiService")
local Lighting=game:GetService("Lighting")
local F=require(script.Parent.Forge)
local star=require(script.Parent.SolarBody)
local gate=require(script.Parent.Orrery)
local sky=require(script.Parent.SkyIsles)
local burst=require(script.Parent.Nova)
local flight=require(script.Parent.OrbitPaths)
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local rgb, xy, offset = Color3.fromRGB, Vector2.new, UDim2.fromOffset
local sin,pi = math.sin,math.pi
local white, ash = rgb(255,255,255), rgb(101,107,119)
local tiers = {
	Common    = {rgb(203,218,238), 1.27, 1.00},
	Rare      = {rgb(17,112,255), 1.44, 1.09},
	Epic      = {rgb(161,46,255), 1.66, 1.18},
	Legendary = {rgb(255,142,15), 1.93, 1.29},
	Mythic    = {rgb(255,6,18), 3.37, 1.53},
}
local function smooth(a,b,t)
	local x = math.clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end
local function mix(a,b,t) return a+(b-a)*t end
local function pulse(t,width) return math.exp(-(t/width)^2) end

-- Save exactly the local view settings this scene owns, even when cancelled.
local function lease()
	local cleanup={}
	local closed=false
	return function(add)
		if add then table.insert(cleanup,add) return end
		if closed then return end
		closed=true
		for i=#cleanup,1,-1 do pcall(cleanup[i]) end
		table.clear(cleanup)
	end
end

local function scene(root,rarities,own)
	local cam=workspace.CurrentCamera
	local origin=C(0,5000,0)
	local stage=F.model(nil,"StarfallStage")
	own(function() stage:Destroy() end)
	local stars={}
	local rng=Random.new()
	local lead,mythic=1,false
	local solo=#rarities==1
	local bodies=F.model(stage,"Stars")
	for i,tier in rarities do
		local spec=tiers[tier] or tiers.Common
		local seed=rng:NextNumber(0,pi*2)
		local red=tier=="Mythic"
		mythic=mythic or red
		stars[i]={draw=star(bodies,i,tier,seed),color=spec[1],weight=spec[3],red=red,phase=seed,
			light=spec[2]+(if red then 0 else rng:NextNumber(0,.19))}
		if spec[3]>stars[lead].weight then lead=i end
	end
	local impact=if mythic then 3.435 else 2.94
	local turn=if mythic then 4.72 else 3.69
	local arrival=turn+1.17
	local tint=stars[lead].color
	local orbit,pull=flight(stars,lead,impact,turn,mythic)
	local gimbal=gate(stage)
	local nova=burst(stage,tint)
	sky(stage,origin)
	local bloom=Instance.new("BloomEffect")
	bloom.Name="Starlight"
	bloom.Size=39
	bloom.Threshold=1.25
	bloom.Intensity=.67
	local grade=Instance.new("ColorCorrectionEffect")
	grade.Name="Twilight"
	grade.Contrast=.08
	grade.Saturation=.14
	own(function() bloom:Destroy() grade:Destroy() end)
	local function keep(obj,key,value)
		local prev=obj[key]
		own(function() obj[key]=prev end)
		obj[key]=value
	end
	keep(cam,"CameraType",Enum.CameraType.Scriptable)
	keep(cam,"FieldOfView",46)
	keep(cam,"Focus",cam.Focus)
	keep(cam,"CFrame",cam.CFrame)
	keep(Lighting,"ClockTime",6.17)
	keep(Lighting,"ExposureCompensation",-.38)
	keep(Lighting,"Ambient",rgb(83,101,149))
	keep(Lighting,"OutdoorAmbient",rgb(157,169,186))
	keep(Lighting,"FogStart",56)
	keep(Lighting,"FogEnd",295)
	keep(Lighting,"FogColor",rgb(61,93,169))
	for _,g in root.Parent.Parent:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g~=root.Parent and
			(g.Name:match("^Riftfall") or g.Name=="TutorialGui") then
			keep(g,"Enabled",false)
		end
	end
	bloom.Parent=cam
	grade.Parent=cam
	local axis=origin*C(0,6,-108)
	local currents,spark=require(script.Parent.Aether)(stage,axis,stars)
	local function render(t)
		if workspace.CurrentCamera~=cam then error("Camera replaced") end
		local size=cam.ViewportSize
		local w,h=size.X,size.Y
		if w<2 or h<2 then return end
		local ratio=math.min(1,w/h)
		local path=orbit(size)
		local rel=t-impact
		local lock=pull(t)
		local hit=smooth(-.05,.1,rel)
		local charge=lock*(1-hit)
		local kick=pulse(rel-.085,.15)
		local arrive=smooth(turn,arrival,t)
		local wave=smooth(.03,1.49,t)
		local open=smooth(.21,.88,t)
		local fly=pulse(t-1.9,.58)
		local flash=pulse(rel,.083)*(if mythic then .91 else .33)
		local after=smooth(arrival+.025,arrival+.31,t)
		local roll=.19*(1-wave)-.14*fly+.066*lock-.11*arrive
		local eye=origin:PointToWorldSpace(V(35*(1-wave)-18*fly+9*arrive,
			-14+15*wave+9*fly-7*arrive,-34+32*wave+24*fly-8*lock+16*arrive+5*kick))
		local aim=axis:PointToWorldSpace(V(-3*(1-wave)+25*fly, -4*(1-wave)-31*fly-26*arrive,0))
		local pose=CFrame.lookAt(eye,aim)*R(0,0,roll)
		cam.CFrame=pose
		cam.Focus=pose*C(0,0,-52)
		local fov=49+9*fly-7*charge+7*kick+5*arrive
		cam.FieldOfView=fov
		local height=2*math.tan(math.rad(fov*.5))
		local function locate(x,y,depth)
			return pose:PointToWorldSpace(V((x-w/2)/h*height*depth,(.5-y/h)*height*depth,-depth))
		end
		local hue=F.ice:Lerp(tint,hit)
		gimbal(axis,t,charge,open*(1-arrive),kick,hue)
		currents(t,charge,kick,hue)
		local peak=if mythic then rgb(255,145,148) else white:Lerp(tint,.18)
		grade.TintColor=rgb(213,228,255):Lerp(peak,hit*lock)
		grade.Brightness=-.062*charge+.1*kick
		Lighting.ExposureCompensation=-.45-.72*charge+.36*kick-.36*hit*lock
		Lighting.FogColor=rgb(61,93,169):Lerp(rgb(112,38,91),if mythic then hit*lock else 0)
		bloom.Intensity=.62+.19*fly+.68*kick
		-- A real perspective frustum, with independent depth changes for both
		-- halves of each binary. Trails stay behind in world space as the lens banks.
		for i,s in stars do
			local x,y,z=path(i,t)
			local launch=smooth(.32,1.62,t)
			local leadScale=if i==lead then lock else 0
			local depth=mix(55,44-12*z-7*fly,launch)
			depth=mix(depth,35-9*z,lock)
			depth=mix(depth,25,arrive)
			local center=locate(x,y,depth)
			local burn=smooth(s.light,s.light+(if s.red then .102 else 1.08),t)
			local color=ash:Lerp(s.color,burn)
			local surge=pulse(t-s.light-(if s.red then .093 else .95),.18)
			local sizeFactor=if solo then 2.25 else 1
			local radius=(.013+.011*launch+.002*z*launch+.002*fly)*sizeFactor
			radius*=(44/depth)^(.55*launch)
			radius=mix(radius,.021+.003*z,lock)
			radius+=leadScale*(.044-.023*charge+.033*kick)
			radius=mix(radius,if solo then .078 else .028,arrive)
			radius*=1+.042*sin(t*5+s.phase)+.15*surge+.38*after
			radius*=.075+.925*smooth(.08,.47,t)
			local physical=math.max(.06,radius*height*depth*ratio)
			s.draw(center,physical,color,t,1+surge+kick)
			spark(i,center,physical,pose,t,color,smooth(arrival-.34,arrival+.06,t),fly+kick)
		end
		nova(pose*C(0,0,-32),rel)
		root.BackgroundColor3=if after>.02 then rgb(217,235,255) elseif t<.25 then rgb(8,15,42) else white:Lerp(tint,.12)
		root.BackgroundTransparency=1-math.max(1-smooth(0,.22,t),flash,after)
	end
	render(if GuiService.ReducedMotionEnabled then arrival-.15 else 0)
	stage.Parent=workspace
	return render,arrival+.32,impact,turn,mythic
end
local retire
local function play(gui,rarities,complete)
	if retire then retire() end
	local root=Instance.new("Frame")
	root.Name="Starfall"
	root.Size=UDim2.fromScale(1,1)
	root.BackgroundColor3=rgb(8,15,57)
	root.BorderSizePixel=0
	root.Active=true
	root.ClipsDescendants=true
	root.ZIndex=20
	root.Parent=gui
	root.BackgroundTransparency=1
	local connection,ended,music,mix
	local release=lease()
	local function stop(ringOut)
		if connection then connection:Disconnect() connection=nil end
		ended=true
		if music then
			if ringOut==true then
				game:GetService("Debris"):AddItem(music,1.2)
			else music:Destroy() end
			music=nil
		end
		if retire==stop then retire=nil end
		release()
	end
	retire=stop
	root.Destroying:Once(stop)
	root.AncestryChanged:Connect(function() if not root:IsDescendantOf(game) then stop() end end)
	local reduced=GuiService.ReducedMotionEnabled
	local function finish(skipped)
		if ended then return end
		stop(not skipped)
		root:Destroy()
		if gui.Parent then
			local wash=Instance.new("Frame")
			wash.Name="Dawn"
			wash.BackgroundColor3=if reduced or skipped then rgb(15,29,59) else rgb(217,235,255)
			wash.BorderSizePixel=0
			wash.Size=UDim2.fromScale(1,1)
			wash.ZIndex=21
			wash.Active=true
			wash.Parent=gui
			task.defer(function()
				if not gui.Parent then return end
				complete(not reduced and not skipped)
				if wash.Parent then
					local tween=game:GetService("TweenService"):Create(wash,TweenInfo.new(.27),{BackgroundTransparency=1})
					tween.Completed:Once(function() wash:Destroy() end)
					tween:Play()
				end
			end)
		end
	end
	local function fail(reason)
		warn("Skipping summon flight: "..tostring(reason))
		finish(true)
	end
	local ok,render,duration,impact,turn,mythic=pcall(scene,root,rarities,release)
	if not ok then fail(render) return end
	music=Instance.new("Folder")
	music.Name="StarfallAudio"
	music.Parent=gui
	local audioOK,score=pcall(function()
		return require(script.Parent.Score)(music,impact,turn,mythic,#rarities==1,reduced)
	end)
	if audioOK then mix=score else music:Destroy() music=nil warn("Summon audio",score) end
	local skip=Instance.new("TextButton")
	skip.Name="Skip"
	skip.AnchorPoint=xy(1,0)
	skip.Position=UDim2.new(1,-17,0,14)
	skip.Size=offset(93,40)
	skip.BackgroundColor3=rgb(13,26,55)
	skip.BackgroundTransparency=.26
	skip.Font=Enum.Font.GothamMedium
	skip.TextColor3=rgb(255,237,193)
	skip.TextSize=16
	skip.Text="Skip  >>"
	skip.ZIndex=22
	skip.Parent=root
	Instance.new("UICorner",skip).CornerRadius=UDim.new(0,10)
	local border=Instance.new("UIStroke")
	border.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
	border.Color=rgb(233,200,127)
	border.Transparency=.38
	border.Parent=skip
	skip.Activated:Connect(function() finish(true) end)
	local elapsed=0
	connection=RunService.PreRender:Connect(function(dt)
		if ended or not gui.Parent or not root.Parent then stop() return end
		elapsed+=math.min(dt,.08)
		if mix then
			local played=pcall(mix,elapsed)
			if not played then mix=nil end
		end
		if elapsed>=(if reduced then .85 else duration) then finish() return end
		-- Reduced motion uses a stationary fully lit formation, after the flash.
		local success,err=pcall(render,if reduced then duration-.47 else elapsed)
		if not success then fail(err) end
	end)
end
return play
