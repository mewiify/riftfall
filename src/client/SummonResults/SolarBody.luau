local F=require(script.Parent.Forge)
local streams=require(script.Parent.Streamers)
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local white=Color3.new(1,1,1)
local sin,cos=math.sin,math.cos
local function loop(anchor,plane,span)
	local beam=Instance.new("Beam")
	beam.Name="Solar prominence"
	local left=F.pin(anchor,V(-.49,.75,0),1.88)
	local right=F.pin(anchor,V(.49,.75,0),-1.88)
	left.CFrame=plane*left.CFrame
	right.CFrame=plane*right.CFrame
	beam.Attachment0=left
	beam.Attachment1=right
	beam.CurveSize0=span
	beam.CurveSize1=span*.74
	beam.LightEmission=.86
	beam.Width0=.077
	beam.Width1=.024
	beam.FaceCamera=true
	beam.Segments=13
	beam.Parent=anchor
	return beam
end
return function(parent,index,tier,seed)
	local m=F.model(parent,"Star"..index)
	m:SetAttribute("Rarity",tier)
	local core=F.ball(m,"Fusion core",1.31,C(),white)
	m.PrimaryPart=core
	local skin=F.ball(m,"Photosphere",1.87,C(),white,.45)
	local flare=F.ball(m,"Chromosphere",2.06,C(),white,.74)
	local shells={}
	for i=1,9 do shells[i]=F.ball(m,"Corona "..i,2.07+.065*i^1.77,C(),white,1-.070*(1-i/10)^1.52) end
	local loops,embers={},{}
	for j=1,8 do
		loops[j]=loop(core,R(0,j*1.37,j*2.4),.54+.33*sin(3*j+seed))
		local q=.036+.02*cos(j*4)
		embers[j]=F.part(m,"Plasma",V(q,.08+.16*j/8,q),R(0,j*1.76,j*.87)*C(1.12+j*.061,0,0),white,F.lit)
	end
	local lamp=Instance.new("PointLight")
	lamp.Range=15
	lamp.Parent=core
	local trace=streams(core)
	local last
	return function(position,radius,color,t,power)
		local angle=t*(2.7+.32*cos(seed))+seed
		if math.abs(m:GetScale()-radius)>.004 then m:ScaleTo(radius) end
		m:PivotTo(C(position)*R(.89*sin(angle),angle*.67,angle*1.31))
		lamp.Brightness=power*2
		lamp.Range=math.min(55,13*radius)
		if last~=color then
			last=color
			skin.Color=color
			core.Color=color:Lerp(white,if color.R<.45 and math.abs(color.R-color.B)<.12 then .52 else .83)
			flare.Color=color
			lamp.Color=color
			for _,p in shells do p.Color=color end
			local seq=ColorSequence.new(color:Lerp(white,.47),color)
			for j,beam in loops do
				beam.Color=seq
				embers[j].Color=color:Lerp(white,.45)
			end
			trace(color)
		end
	end
end