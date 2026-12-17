-- Separate cliff, sanctuary, cypress and cataract assemblies, in three depth ranges.
local F=require(script.Parent.Forge)
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local rgb=Color3.fromRGB
local basalt=rgb(54,67,105)
local moss=rgb(55,143,142)
local cliff=Enum.Material.Slate
local function sanctuary(base,cf,scale)
	local temple=F.model(base,"Beacon")
	local function block(name,w,y,h,color,material)
		return F.part(temple,name,V(w,h,w),C(0,y,0),color,material)
	end
	block("Foot",5.9,.64,1.28,F.stone,cliff)
	block("Plinth",4.3,1.7,.95,F.brass,F.metal)
	block("Tower",3.7,5.6,7.2,rgb(161,162,169),Enum.Material.Marble)
	block("Balcony",4.7,9,.61,F.gold,F.metal)
	block("Lantern",2.5,10.96,3.4,rgb(189,143,82),F.lit)
	for j=0,3 do
		local turn=R(0,pi*j/2,0)
		F.part(temple,"Post",V(.41,4,.41),turn*C(1.6,11,1.6),F.brass,F.metal)
		F.part(temple,"Window",V(.54,4,.16),turn*C(0,5.8,1.84),rgb(53,151,196),F.lit)
		F.part(temple,"Roof",V(5.63,3.6,2.86),turn*C(0,14.5,1.41)*R(0,pi,0),F.void,cliff,Enum.PartType.Wedge)
	end
	block("Cornice",6.1,12.8,.47,F.gold,F.metal)
	block("Finial",.4,17.6,3.8,F.gold,F.metal)
	F.ball(temple,"Beacon spark",.78,C(0,19.53,0),F.rim)
	temple:ScaleTo(scale)
	temple:PivotTo(cf)
end
local function tree(base,cf,s)
	local m=F.model(base,"Cypress")
	F.part(m,"Trunk",V(.41,3,.41),C(0,1.48,0),F.void)
	for j=1,3 do
		local d=3.77-j*.64
		F.part(m,"Boughs",V(d,d,d),C(0,1.6+j*1.72,0)*R(.7,.4*j,.72),rgb(23+7*j,69+22*j,89+16*j),Enum.Material.Grass)
	end
	m:ScaleTo(s)
	m:PivotTo(cf)
end
local function isle(world,cf,s,seed)
	local m=F.model(world,"Drifting isle "..seed)
	local rng=Random.new(seed)
	local function rand(a,b) return rng:NextNumber(a,b) end
	for j=1,13 do
		local a=R(0,2*pi*j/13,0)
		local w,h=rand(4,7),rand(9,22)
		local at=a*C(0,rand(-1,1),rand(7.7,10))
		F.part(m,"Cliff",V(w,h,w),at*C(0,-h*.47,0)*R(-.18,0,.16),basalt:Lerp(F.void,rand(0,.64)),cliff)
		F.part(m,"Turf",V(w+.24,1.38,w+.24),at*C(0,.22,0)*R(0,0,.16),moss,Enum.Material.Grass)
	end
	F.part(m,"Crag",V(15,23,16),C(0,-9,0)*R(.4,.3,.63),F.stone,cliff)
	F.part(m,"Court",V(1.4,20,20),C(0,1,0)*R(0,0,pi/2),moss,Enum.Material.Grass,Enum.PartType.Cylinder)
	if seed%3==1 then
		sanctuary(m,C(-1.2,1,0)*R(0,.64,0),1.06)
		if seed%2==0 then sanctuary(m,C(4,1,-4)*R(0,.64,0),.62) end
	elseif seed%3==2 then
		for j=-2,2 do
			local a=C(3.5*j,3,j%2*3)*R(.14*j,.6,-.21*j)
			local h=23-5*math.abs(j)
			F.spire(m,a,5,h,4,basalt,cliff,.78)
			F.spire(m,a*C(0,2,2.1),.55,h*.62,.16,rgb(52,138,198),F.lit,.78)
		end
	else
		for j=1,5 do tree(m,C(rand(-5,5),1,rand(-4,4)),rand(1.12,2.03)) end
	end
	for j=1,6 do
		tree(m,R(0,j*1.05,0)*C(0,1,8),rand(.56,1.14))
	end
	local fall=F.model(m,"Waterfall")
	for j=1,5 do
		local h=rand(28,54)
		F.part(fall,"Water",V(rand(.33,.84),h,.36),C(-4+j*.58,1-h/2,14.34+j*.12)*R(-.034,0,0),
			if j%2==1 then F.ice else rgb(128,191,255),F.lit,nil,.48+.06*j)
	end
	for j=1,7 do
		local w=rand(.59,2.23)
		F.part(m,"Fragment",V(w,w*1.38,w),R(0,j*1.78,0)*C(0,rand(-22,-9),rand(12,18))*R(.37,j,.72),basalt,cliff)
	end
	m:ScaleTo(s)
	m:PivotTo(cf)
end
return function(world,origin)
	local islands=F.model(world,"Sunken archipelago")
	for i,v in {{-65,-32,-106,1.22},{75,-35,-143,1.44},{-48,-33,-70,.68},{-120,38,-216,1.48},
		{126,38,-225,1.18},{-44,-66,-221,1.66},{35,-48,-171,.87},{-14,-84,-260,1.15}} do
		isle(islands,origin*C(v[1],v[2],v[3])*R(0,.38*sin(i),0),v[4],i*53)
	end
	local dust=F.model(world,"Aether")
	local rng=Random.new(33)
	for i=1,168 do
		local x,y,z=rng:NextNumber(-100,100),rng:NextNumber(-61,80),rng:NextNumber(-166,-38)
		local d=rng:NextNumber(.06,.27)
		F.ball(dust,"Mote",d,origin*C(x,y,z),if i%3==1 then F.rim else F.ice,.34)
	end
end