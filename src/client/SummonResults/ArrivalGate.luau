local P=require(script.Parent.ArrivalPlan)
local F=require(script.Parent.Forge)
local e=P.ease
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local rgb=Color3.fromRGB
local sin,cos,pi=math.sin,math.cos,math.pi
local ice=rgb(149,224,255)
local light=rgb(255,249,228)
return function(gui,plan,own)
	local cam=Instance.new("Camera")
	own(function() cam:Destroy() end)
	local root=gui.RiftArrival
	local origin=C(0,850,0)
	local world=F.model(nil,"RiftArrivalSet")
	own(function() world:Destroy() end)
	local ring=require(script.Parent.Orrery)(world)
	local sky=require(script.Parent.SkyIsles)
	sky(world,origin*C(0,8,0))
	local gate=F.model(world,"Gate effects")
	own(function() gate:Destroy() end)
	local currents=require(script.Parent.Aether)(gate,origin,{})
	local spark=F.ball(gate,"Key",.92,origin,ice)
	local stars={}
	for i,v in plan.all do
		stars[i]={pos=origin.Position,radius=0,color=ice}
	end
	local tear,shards={},{}
	local points={-.92,-2.8,.43,-1.9,.76,0,2.96,-.66,2.22,.5,2.88}
	for j=1,#points-1 do
		local a,b=V(points[j],(j-6)*3,0),V(points[j+1],(j-5)*3,0)
		local line=F.part(gate,"Fault",V(.2,.1,1),C(),light,F.lit)
		local rim=F.part(gate,"Fracture",V(.2,.1,1),C(),ice,F.lit)
		tear[j]={line,rim,CFrame.lookAt((a+b)/2,b,V(0,0,1)), (b-a).Magnitude}
	end
	for i=1,42 do
		local p=F.part(gate,"Fracture debris",V(.17,.5,1),C(),ice,F.lit,Enum.PartType.Wedge)
		shards[i]=p
	end
	local function keep(o,k,v)
		local old=o[k]
		own(function() o[k]=old end)
		o[k]=v
	end
	for _,g in gui.Parent:GetChildren() do
		if g:IsA("ScreenGui") and g~=gui and g.Enabled and (g.Name:match("^Riftfall") or g.Name=="TutorialGui") then
			keep(g,"Enabled",false)
		end
	end
	local project=require(script.Parent.ArrivalProjection)(root,world,cam,plan,stars,tear,shards,spark,gate["Aether currents"].Spindle)
	local function view(x,y,z,aim,fov,roll)
		cam.CameraType=Enum.CameraType.Scriptable
		cam.Focus=origin
		cam.CFrame=origin*CFrame.lookAt(V(x,y,z),V(0,aim,0))*R(0,0,roll)
		cam.FieldOfView=fov
	end
	return function(t,v,u)
		local reduced=plan.reduced
		local portrait=math.clamp(.96-root.AbsoluteSize.X/math.max(1,root.AbsoluteSize.Y),0,.62)
		if v then

			local f=if reduced then 0 else u
			local broken=if v.myth and not reduced then e(.44,.9,u)*(1-e(2.98,3.4,u)) else 0
			local move=if broken>.99 then .9 else f
			view(4*sin(move*.65),-3,76+portrait*54-4*sin(move*.5),0,46,0)
			ring(origin,2.35+move*.13,1,.3,0,v.color,broken)
			project(t,v,u,v.color:Lerp(rgb(170,183,206),broken))
			return 0,0
		end

		if reduced then t=2.95 end
		local inhale=e(3.28,3.75,t)
		local rush=math.max(0,t-4.09)
		local open=if t>=4 then 1 else 0
		local dive=e(0,.53,rush)^2
		local clock=math.min(t,3.75)+rush
		local charge=e(.8,2.14,t)
		local rank=math.clamp(1+math.floor((t-2.2+.00001)/.16),1,plan.lead.rank)
		local col=if t<2.2 then ice else P.color(rank)
		local key=e(0,.8,t)
		local push=e(0,3.55,t)
		local shake=if reduced then 0 else .78*math.exp(-rush*8)*e(0,.043,rush)
		local z=52+portrait*39-7*push
		view((1-dive)*(6*(1-push)+shake*math.noise(rush*31,1)*2),
			(-17+15*push)*(1-dive)+shake*math.noise(1,rush*33),z*(1-dive)+.7,
			-5*(1-key),48-6*push-5*inhale+15*dive,.072*(1-key)+shake*.036*sin(62*rush))
		ring(origin,clock,charge,open,inhale,col,0)
		spark.Transparency=e(.8,.95,t)
		spark.CFrame=origin*C(2*sin(key*pi),9-9*key,15-7*key)
		currents(clock,charge*(.18+.79*inhale),open,col)
		for i,result in plan.all do
			local lead=i==plan.lead.i
			local rise=e(.83+(i-1)*.049,1.87+(i-1)*.03,t)
			local focus=if lead then e(1.74,2.2,t) else 0
			local a=2*pi*(i-1)/#stars+clock*.79+rise*.86
			local orbit=(1-focus)*(1-inhale)
			local pos=(origin*C(13*cos(a)*orbit,(-16*(1-rise)+8*sin(a)*rise)*orbit,10+3*sin(a*2)*orbit)).Position
			local color=if lead then col elseif t<2.2 then ice else result.color
			local radius=(.72+1.42*focus)*(1-inhale*.94)*rise
			stars[i].pos=pos
			stars[i].radius=radius
			stars[i].color=color
		end
		for j,p in tear do
			local w=(.23+10*e(.08,.44,rush))*(.38+sin(j*.29))
			for i=1,2 do
				local part=p[i]
				part.Transparency=if open==0 then 1 elseif i==1 then 0 else .35
				part.Color=if i==1 then light else col
				part.CFrame=origin*C(0,0,9-i*.42)*p[3]
				part.Size=V(w*(if i==1 then 1 else 2.1),.23,p[4]+.38)
			end
		end
		for i,p in shards do
			local a=i*2.4
			local r=4+i%13+38*rush^1.4
			local size=.34+.17*(i%6)
			p.Transparency=if open==0 then 1 else .04
			p.Color=if i%3==0 then light else col
			p.Size=V(.26,size,2.7*size)
			p.CFrame=origin*C(r*cos(a),r*sin(a),10+rush*(42+i%15*4))*R(a+8*rush,a,3*a)
		end
		project(t,nil,0,col)
		return if reduced then .17 else math.max(1-.76*e(0,.7,t)-.24*charge,.7*inhale*(1-open)),
			if reduced then 0 else .10*open*(1-e(.08,.24,rush))+e(.135,.44,rush)
	end
end
