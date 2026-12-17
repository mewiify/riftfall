local F=require(script.Parent.Forge)
local C,R,V=CFrame.new,CFrame.Angles,Vector3.new
local sin,cos,pi=math.sin,math.cos,math.pi
-- Tilted expanding shock fronts and independently tumbling ejecta.
return function(world,tint)
	local m=F.model(world,"Supernova")
	local shock=F.ring(m,"Shock front",8,.092,.17,54,0,tint,F.lit)
	local echo=F.ring(m,"Refraction",8,.046,.11,54,0,F.rim,F.lit,.74)
	local spears={}
	local rand=Random.new()
	for i=1,48 do
		local h=rand:NextNumber(.32,2.45)
		local d=h*rand:NextNumber(.019,.088)
		local part=F.part(m,"Ejecta",V(d,h,d),C(),if i%3==2 then F.rim else tint,F.lit)
		spears[i]={part,rand:NextNumber(.48,1.2),rand:NextNumber(-.43,.64),rand:NextNumber(-.087,.087)}
	end
	local live=false
	m.Parent=nil
	world.Destroying:Once(function() m:Destroy() end)
	return function(cf,age)
		local visible=age>0 and age<.91
		if live~=visible then m.Parent=if visible then world else nil live=visible end
		if not visible then return end
		local u=age/.91
		local q=1-(1-u)^2
		shock:ScaleTo(.2+q*5)
		shock:PivotTo(cf*R(.33,.21,.9*u))
		echo:ScaleTo(.17+q*4.03)
		echo:PivotTo(cf*R(-.59,.12,-1.8*u))
		for _,ring in {shock,echo} do
			for _,p in ring:GetChildren() do p.Transparency=u^.76 end
		end
		for i,v in spears do
			local a=i*2*pi/#spears+v[4]+q*.24
			local d=(2+q*39)*v[2]
			v[1].CFrame=cf*R(0,0,a)*C(0,d,v[3]*d)*R(v[3],i+age*7,u^2*24*v[4])
			v[1].Transparency=u^1.6
		end
	end
end