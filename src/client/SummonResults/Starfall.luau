-- A private 3D set for the local player. No image assets are used during flight.
local RunService=game:GetService("RunService")
local GuiService=game:GetService("GuiService")
local Settings=require(script.Parent.Parent.Settings)
local Lighting=game:GetService("Lighting")
local F=require(script.Parent.Forge)
local star=require(script.Parent.SolarBody)
local plume=require(script.Parent.Streamers)
local sky=require(script.Parent.SkyIsles)
local burst=require(script.Parent.Nova)
local flight=require(script.Parent.Descent)
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local rgb, xy, offset = Color3.fromRGB, Vector2.new, UDim2.fromOffset
local sin,pi = math.sin,math.pi
local white, ash = rgb(255,255,255), rgb(105,111,124)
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
	local origin=C(0,320,0)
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
			tail=plume(stage,seed)}
		if spec[3]>stars[lead].weight then lead=i end
	end
	local impact=if mythic then 3.14 else 2.84
	local arrival=if mythic then 4.98 else 4.30
	local path,side=flight(stars,rng,impact,arrival)
	local nova=if mythic then burst(stage,stars[lead].color) else nil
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
	keep(Lighting,"ClockTime",6.62)
	local air=Lighting:FindFirstChildOfClass("Atmosphere")
	if not air then
		air=Instance.new("Atmosphere")
		own(function() air:Destroy() end)
		air.Density=.32
		air.Offset=.08
		air.Haze=1.75
		air.Color=rgb(160,183,241)
		air.Decay=rgb(212,144,171)
		air.Parent=Lighting
	end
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
	local clouds=workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds=Instance.new("Clouds")
		own(function() clouds:Destroy() end)
		clouds.Cover=.44
		clouds.Density=.48
		clouds.Color=rgb(211,209,246)
		clouds.Parent=workspace.Terrain
	end
	local reduced=Settings.reducedMotion() or Settings.get("reducedEffects")
	local function render(t)
		if workspace.CurrentCamera~=cam then error("Camera replaced") end
		local w,h=cam.ViewportSize.X,cam.ViewportSize.Y
		if w<2 or h<2 then return end
		local ratio=math.min(1,w/h)
		local u=math.clamp(t/arrival,0,1)
		local rel=t-impact
		local charge=if mythic then pulse(rel+.16,.19) else 0
		local kick=if mythic then pulse(rel-.1,.17) else 0
		local blaze=if mythic then pulse(rel-.13,.55) else 0
		local reveal=smooth(arrival-.17,arrival+.12,t)
		local entry=smooth(.23,2.72,t)
		local dive=smooth(0,arrival,t)
		local eye=origin:PointToWorldSpace(V(side*(12-24*u),32-60*u*u,17-15*u+2.5*kick))
		local pose=C(eye)*R(.68-1.04*dive-.085*u,.093*side*sin(u*pi),side*(.09-.23*dive)+.027*kick)
		cam.CFrame=pose
		cam.Focus=pose*C(0,0,-44)
		local fov=55+7*sin(pi*u)-6*charge+5*kick-9*u^4
		cam.FieldOfView=fov
		local height=2*math.tan(math.rad(fov*.5))
		Lighting.ClockTime=6.58+.38*dive
		Lighting.ExposureCompensation=-.37-.5*charge+.3*kick-.17*blaze
		Lighting.FogColor=rgb(70,97,175):Lerp(rgb(161,88,130),blaze)
		grade.TintColor=rgb(187,202,255):Lerp(rgb(255,229,239),dive):Lerp(rgb(255,149,153),blaze)
		grade.Brightness=-.085*charge+.085*kick
		bloom.Intensity=.49+.22*entry+.46*kick
		local function locate(x,y,z)
			return pose:PointToWorldSpace(V((x-.5)*w/h*height*z,(.5-y)*height*z,-z))
		end
		for i,s in stars do
			local x,y,z=path(i,t)
			local pastX,pastY=path(i,t-.16)
			local turn=math.atan2((x-pastX)*w/h,.065+math.max(0,y-pastY))
			local fall=if solo then -side*.43 else -side*.225+.079*sin(s.phase+t*1.4)
			local direction=fall+turn*.63
			local heat=smooth(s.start,s.start+s.duration,t)
			local flare=pulse(t-s.start-s.duration*.82,.21)
			local col=ash:Lerp(s.color,heat)
			local size=(.011+.0095*entry+.004*u+.005*flare)*(1+.047*sin(t*5+s.phase))
			size*=math.clamp(((60-32*u)/z)^.69,.78,1.24)
			if s.red then size+=.016*blaze+.010*kick end
			if solo then size*=2.07 else size*=math.clamp(.54+.3*w/h,.8,1) end
			local radius=math.max(.08,size*height*z*ratio)
			local center=locate(x,y,z)
			s.draw(center,radius,col,t,.33+heat+flare,heat)
			s.tail(C(center)*pose.Rotation*R(0,0,direction),radius,t,heat,col,entry+u*.70,turn*.37+.05*sin(s.phase+t*2.3))
			if i==lead and nova then
				local bx,by,bz=path(i,impact)
				nova(C(locate(bx,by,bz+3))*pose.Rotation,rel)
			end
		end
		local flash=if mythic then .82*pulse(rel,.069) else 0
		root.BackgroundColor3=if t<.22 then rgb(9,19,48) elseif reveal>0 then rgb(217,235,255) else rgb(255,218,209)
		root.BackgroundTransparency=1-math.max(1-smooth(0,.21,t),flash,reveal)
	end
	render(if reduced then arrival-.4 else 0)
	stage.Parent=workspace
	return render,arrival+.14,impact,arrival,mythic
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
	local reduced=Settings.reducedMotion() or Settings.get("reducedEffects")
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
