-- All geometry is built in local coordinates with the model pivot as its origin.
local F={}
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local rgb=Color3.fromRGB
F.brass=rgb(203,126,48)
F.gold=rgb(255,208,109)
F.rim=rgb(255,225,149)
F.stone=rgb(51,63,102)
F.void=rgb(24,28,62)
F.ice=rgb(76,221,255)
F.metal=Enum.Material.Metal
F.lit=Enum.Material.Neon
function F.model(parent,name)
	local m=Instance.new("Model")
	m.Name=name
	m.WorldPivot=CFrame.identity
	m.Parent=parent
	return m
end
function F.part(parent,name,size,cf,color,mat,shape,alpha)
	local p=Instance.new("Part")
	p.Name=name
	p.Anchored=true
	p.CanCollide=false
	p.CanTouch=false
	p.CanQuery=false
	p.CastShadow=false
	p.Shape=shape or Enum.PartType.Block
	p.Size=size
	p.CFrame=cf
	p.Material=mat or Enum.Material.SmoothPlastic
	p.Color=color
	p.Transparency=alpha or 0
	p.Parent=parent
	return p
end
function F.ball(parent,name,d,cf,color,alpha)
	return F.part(parent,name,V(d,d,d),cf,color,F.lit,Enum.PartType.Ball,alpha)
end
function F.pin(p,pos,tilt)
	local a=Instance.new("Attachment")
	a.CFrame=C(pos)*R(0,0,tilt or 0)
	a.Parent=p
	return a
end
-- Four cut faces meet at the ridge. The two ends have independent tapers.
function F.spire(parent,cf,w,h,d,col,mat,cut)
	local m=F.model(parent,"Cut crystal")
	for _,s in {-1,1} do
		for _,sign in {-1,1} do
			local length=h*(if sign==1 then cut or .68 else 1-(cut or .68))
			local basis=cf*R(0,0,if sign==1 then 0 else math.pi)
			local face=basis*C(s*w/4,length/2,0)*R(0,-s*math.pi/2,0)
			F.part(m,"Facet",V(d,length,w/2),face,if s==1 then col else col:Lerp(F.void,.16),mat,Enum.PartType.Wedge)
		end
	end
	return m
end
function F.ring(m,name,r,w,d,n,z,col,mat,fill)
	local ring=F.model(m,name)
	local chord=2*r*math.tan(math.pi/n)*(fill or 1.008)
	for i=1,n do
		F.part(ring,"Arc",V(chord,w,d),R(0,0,i*2*math.pi/n)*C(0,r,z),col,mat)
	end
	return ring
end
return F