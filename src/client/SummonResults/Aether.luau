-- Each curved strand has two moving controls in 3D, with no texture.
local F=require(script.Parent.Forge)
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local sin,cos,pi=math.sin,math.cos,math.pi
local white=Color3.new(1,1,1)
local function arc(anchor,name)
	local a,b=F.pin(anchor,V()),F.pin(anchor,V())
	local beam=Instance.new("Beam")
	beam.Name=name
	beam.Attachment0=a
	beam.Attachment1=b
	beam.FaceCamera=true
	beam.LightInfluence=0
	beam.LightEmission=.86
	beam.Segments=22
	beam.Enabled=false
	beam.Parent=anchor
	return function(p,q,c,d,width,tint)
		beam.Enabled=width>.005
		if not beam.Enabled then return end
		a.CFrame=p
		b.CFrame=q
		beam.CurveSize0=c
		beam.CurveSize1=d
		beam.Width0=width
		beam.Width1=width*.18
		beam.Color=ColorSequence.new(tint,tint:Lerp(white,.82))
	end
end
return function(world,gate,stars)
	local m=F.model(world,"Aether currents")
	local mount=F.part(m,"Spindle",V(.1,.1,.1),gate,F.void,nil,nil,1)
	local coils={}
	for i=1,16 do coils[i]=arc(mount,"Induction") end
	local paths={}
	for i=1,#stars do
		local stem=F.part(m,"Celestial anchor "..i,V(.1,.1,.1),C(),F.void,nil,nil,1)
		local rays={arc(stem,"Crown"),arc(stem,"Root")}
		local flecks={}
		for j=1,7 do
			flecks[j]=F.part(m,"Cinder",V(.04,.04,.14),C(),F.gold,F.lit,nil,1)
		end
		paths[i]={stem=stem,rays=rays,flecks=flecks}
	end
	local function current(t,charge,kick,color)
		local opening=math.exp(-((t-.49)/.37)^2)
		local power=opening+.85*charge+kick
		for i,coil in coils do
			local offset=(i%2)*.08
			local a=math.floor((i-1)/2)*pi/4+t*1.24+offset
			local swirl=sin(t*4+i*.11)
			local start=R(0,0,a)*C(0,24+3*swirl,2)*R(-.3,.35,-.4)
			local tip=R(0,0,a-1.18-.26*swirl)*C(0,3+kick*18,11+3*swirl+kick*14)*R(0,.72,1.93)
			coil(start,tip,12+4*swirl,15+offset*33,power*(if i%2==0 then .21 else .068),if i%2==0 then color else F.rim)
		end
	end
	local function spark(i,center,radius,pose,t,color,landing,flow)
		local path=paths[i]
		local base=C(center)*pose.Rotation
		path.stem.CFrame=base
		for j,part in path.flecks do
			local u=(j*.618+i*.231+t*(1.24+.16*sin(i+j)))%1
			local a=2.4*j+i+t*(.81+.43*cos(j))
			local size=radius*(.018+.023*sin(u*pi))
			local orbit=radius*(1.13+u*(.98+.73*flow))
			part.Size=V(size,size,size*(1.8+flow*5))
			part.CFrame=base*R(0,0,a)*C(0,orbit,-radius*(.3+u*4))*R(.46,.34,0)
			part.Color=color:Lerp(white,.41)
			part.Transparency=1-sin(u*pi)^.8*.89
		end
		for j,ray in path.rays do
			local sign=if j==1 then 1 else -1
			local theta=sign*pi/2
			ray(R(0,0,theta+.27*(1-landing)),C(0,sign*radius*10*landing,-.1)*R(0,0,theta),
				radius*3,radius*4,landing^2*radius*.35,color)
		end
	end
	return current,spark
end