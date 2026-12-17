-- Gimbals have different bearings, each cardinal needle is an individual assembly.
local F=require(script.Parent.Forge)
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local rgb=Color3.fromRGB
return function(parent)
	local gate=F.model(parent,"Armillary Gate")
	local carriage=F.model(gate,"Outer bearing")
	F.ring(carriage,"Dark steel rim",26,2.3,2.2,56,0,F.void,F.metal)
	F.ring(carriage,"Raised lip",27.14,.42,2.55,56,0,F.gold,F.metal)
	F.ring(carriage,"Inner bevel",24.94,.62,2.56,56,0,F.brass,F.metal)
	F.ring(carriage,"Gold wire",24.55,.115,.24,56,1.25,F.rim,F.lit)
	for i=1,64 do
		local a=R(0,0,i*pi/32)
		F.part(carriage,"Hour index",V(if i%4==0 then .46 else .21,if i%4==0 then 1.5 else .65,.27),
			a*C(0,26,1.18),if i%4==0 then F.rim else F.gold,if i%4==0 then F.lit else F.metal)
	end
	local equator=F.model(gate,"Ecliptic")
	F.ring(equator,"Teeth",21.1,.86,.96,44,0,F.gold,F.metal,.92)
	F.ring(equator,"Orbit",20.38,.125,.24,48,.3,Color3.fromRGB(58,168,213),F.lit)
	local dial=F.model(gate,"Inner bearing")
	F.ring(dial,"Bronze",15.2,.6,.92,40,0,F.brass,F.metal)
	F.ring(dial,"Aether",14.75,.19,.37,40,.3,F.rim,F.lit)
	for i=1,12 do
		local a=R(0,0,i*pi/6)
		F.spire(dial,a*C(0,15,.36),1.3,3.8,.71,F.gold,F.metal,.36)
		F.ball(dial,"Inset",.59,a*C(0,15,.85),F.ice)
	end
	local needles={}
	for i=1,8 do
		local m=F.model(gate,"Compass needle "..i)
		local h=if i%2==0 then 1 else .67
		F.spire(m,C(),4.1*h,15*h,1.55,F.brass,F.metal,.59)
		F.spire(m,C(0,0,.95),3.24*h,14.15*h,.6,F.gold,F.metal,.59)
		F.spire(m,C(0,0,1.33),1.51*h,10.61*h,.33,F.void,F.metal,.59)
		F.spire(m,C(0,0,1.55),.6*h,8.44*h,.17,F.rim,F.lit,.59)
		F.part(m,"Gem bezel",V(2*h,2*h,.62),C(0,0,1.66)*R(0,0,pi/4),F.gold,F.metal)
		F.part(m,"Sapphire",V(1.35*h,1.35*h,.67),C(0,0,1.75)*R(0,0,pi/4),F.ice,F.lit)
		needles[i]=m
	end
	local center=F.model(gate,"Rift throat")
	local dark=F.ball(center,"Event horizon",22,C(),rgb(7,4,26))
	local halo=F.ring(center,"Limb",11.19,.38,.4,48,0,F.ice,F.lit)
	for j=1,3 do
		local ring=F.ring(center,"Plasma stream",11.5+.49*j,.11,.11,36,0,if j==2 then F.ice else rgb(118,123,255),F.lit,.78)
		ring:PivotTo(R(.4*j,0,.7*j))
	end
	local lamp=Instance.new("PointLight",dark)
	lamp.Range=24
	local ease=require(script.Parent.ArrivalPlan).ease
	local rings={carriage,equator,dial}
	local edges={carriage["Gold wire"],equator.Orbit,dial.Aether}
	local last={}
	local function turn(t,i)
		local u=t-.8-.44*(i-1)
		return -.083*ease(-.13,0,u)+.52*ease(0,.35,u)-.085*ease(.35,.54,u)
			+math.max(0,u)^1.4*(.13+.12*i)
	end
	local fragments={}
	for j,m in rings do
		for _,p in m:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(fragments,{p,p.CFrame,j})
			end
		end
	end
	local broken=false
	return function(base,t,charge,open,power,col,breakup)
		local theta=turn(t,1)+.32*open
		local axis=base*R(.1+.14*cos(theta),.24*cos(2*theta),theta)
		local frames={axis,base*R(.57*cos(turn(t,2)),.34*sin(turn(t,2)),-turn(t,2)),
			base*R(-.39*sin(turn(t,3)),.6*cos(turn(t,3)),turn(t,3))}
		if breakup>0 or broken then
			for i,f in fragments do
				local q=f[2]
				local dir=q.Position.Unit
				local shift=dir*(7+12*sin(i*93)) + V(0,0,18*sin(2*i))
				f[1].CFrame=frames[f[3]]*(q+shift*breakup)*R(i%4*breakup,breakup*sin(i)*4,0)
			end
			broken=breakup>0
		else
			for j,m in rings do m:PivotTo(frames[j]) end
		end
		for i,m in needles do
			m:PivotTo(axis*R(0,0,i*pi/4)*C(0,26+open*2+power*4+breakup*8,1.65+charge*1.64)*R(-.46*open,0,0))
		end
		center:PivotTo(base*C(0,0,-8)*R(0,0,-theta*1.7))
		local scale=.4+.4*charge+.21*open
		if math.abs(center:GetScale()-scale)>.005 then center:ScaleTo(scale) end
		lamp.Color=col
		lamp.Brightness=.3+charge+5*power
		for i,edge in edges do
			local c=if t<.8+.44*(i-1) then F.void elseif t<2.2 then F.rim else col
			if last[i]~=c then
				last[i]=c
				for _,p in edge:GetChildren() do p.Color=c end
			end
		end
		if last[4]~=col then
			last[4]=col
			for _,p in halo:GetChildren() do p.Color=col end
		end
	end
end
