-- The ablation plume follows the direction of travel. The cold end retains the
-- earlier color while heat builds at the bow. All ribbon controls are in studs.
local F=require(script.Parent.Forge)
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos=math.sin,math.cos
local white=Color3.new(1,1,1)
local ash=Color3.fromRGB(126,144,171)
local function ribbon(m,name,width,opacity,emit)
	local a,b=F.pin(m,V()),F.pin(m,V())
	local beam=Instance.new("Beam")
	beam.Name=name
	beam.Attachment0=a
	beam.Attachment1=b
	beam.LightInfluence=0
	beam.LightEmission=emit
	beam.FaceCamera=true
	beam.Segments=24
	beam.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1-opacity),NumberSequenceKeypoint.new(.33,1-.78*opacity),
		NumberSequenceKeypoint.new(.8,1-.22*opacity),NumberSequenceKeypoint.new(1,1)})
	beam.Parent=m
	return function(r,length,offset,sway,curve,gradient)
		a.CFrame=C(offset*r,.21*r,0)*R(0,0,1.571+sway)
		b.CFrame=C(curve+offset*.19*r,length,-.17*length)*R(0,0,1.571-1.3*curve/length)
		beam.Width0=r*width
		beam.Width1=.014*r
		beam.CurveSize0=length*.32
		beam.CurveSize1=length*.39
		beam.Color=gradient
	end
end
return function(model,seed)
	local tail=F.model(model,"Ablation wake")
	local m=F.part(tail,"Flow",V(.05,.05,.05),C(),white,nil,nil,1)
	local mist=ribbon(m,"Envelope",3.33,.18,.78)
	local gas=ribbon(m,"Plasma",1.66,.64,.76)
	local hot=ribbon(m,"Filament",.42,.98,.81)
	local edgeA=ribbon(m,"Vortex L",.109,.86,1)
	local edgeB=ribbon(m,"Vortex R",.078,.88,1)
	local flecks={}
	for i=1,17 do
		flecks[i]=F.part(tail,"Fragment",V(.05,.05,.05),C(),white,F.lit,nil,1)
	end
	local last,gradient,spine
	return function(cf,r,t,heat,col,speed,curve)
		m.CFrame=cf
		local length=r*(9+speed*6+heat*3)*(1+.052*sin(6*t+seed))
		if last~=col then
			last=col
			gradient=ColorSequence.new({ColorSequenceKeypoint.new(0,col),
				ColorSequenceKeypoint.new(.30,col:Lerp(ash,.13)),
				ColorSequenceKeypoint.new(1,ash:Lerp(col,.19))})
			spine=ColorSequence.new(col:Lerp(white,.63),col)
		end
		local d=curve*length
		local wobble=sin(t*5+seed)*.081
		mist(r,length*.85,0,0,d*.7,gradient)
		gas(r,length,0,0,d,gradient)
		hot(r,length*.94,0,wobble*.24,d*.9,spine)
		edgeA(r,length*.65,-.74,.13+wobble,d*.39-r*.85,gradient)
		edgeB(r,length*.79,.76,-.12+wobble,d*.66+r*.72,gradient)
		for j,p in flecks do
			local q=(j*.618+seed+t*(1.26+.36*cos(j*3)))%1
			local a=j*2.4+seed+.5*t
			local dx=cos(a)*(.82+q*(2.3+sin(j)))*r
			local size=(.032+.039*math.abs(sin(j*7)))*r
			p.CFrame=cf*C(dx+d*q*q*.47,q*length*.69,r*sin(a)-q*r)*R(.12*sin(a),0,-dx/length)
			p.Size=V(size,size*(2.3+q*9),size)
			p.Transparency=1-(1-q)^1.16*(.19+.8*heat)
			p.Color=col:Lerp(white,.43)
		end
	end
end