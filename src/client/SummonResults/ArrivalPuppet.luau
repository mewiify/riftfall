-- Read the original atlas through Art.actor. The hidden mount parks its automatic
-- clock. Move only the stage so the summon can sample the same layers deterministically.
local V=Vector2.new
local uv=UDim2.fromScale
local sockets={
	Tracker={Far={267/333,122/458,51/218,53/327},Lift={267/333,122/458,45/354,93/248},
		CastArm={267/333,122/458,56/414,77/168},Palm={65/333,117/458,334/384,65/226},Throw={65/333,117/458,360/414,77/168}},
	Alchemist={Near={131/482,105/625,263/312,81/320},Far={356/482,137/625,45/292,49/327},
		CastNear={131/482,105/625,62/319,55/269},CastFar={356/482,137/625,252/310,52/266}},
}
local elbows={Forearm={78/216,86/298},Raise={83/192,298/365},Punch={88/447,123/248},SlamFist={106/246,76/490}}
local function offset(v,x,y)
	local a=math.rad(v.Rotation)
	local dx,dy=v.Size.X.Scale*(x-.5),v.Size.Y.Scale*(y-.5)
	return V(dx*math.cos(a)-dy*math.sin(a),dx*math.sin(a)+dy*math.cos(a))
end
local function pin(part,target,x,y,u,v)
	local p=V(target.Position.X.Scale,target.Position.Y.Scale)+offset(target,x,y)-offset(part,u,v)
	part.Position=uv(p.X,p.Y)
end
local function attach(id,p,d)
	if id=="Brawler" then
		local joint=elbows[d.Forearm]
		pin(p.Forearm,p.Upper,56/157,202/225,joint[1],joint[2])
	elseif id=="Warden" then
		pin(p.Shield,p["Arm-shield"],247/315,400/474,309/457,402/898)
	elseif id=="Sniper" then
		pin(p.Near,p.Gloves,185/921,170/212,248/282,239/284)
		pin(p.Far,p.Gloves,517/921,163/212,204/237,330/372)
	elseif id=="Skater" and p.Stick.Visible then
		pin(p.Stick,p.Blocker,148/288,293/415,274/795,323/669)
		if d.Catcher=="Grip" then pin(p.Catcher,p.Stick,468/795,563/669,317/372,186/254) end
	elseif id=="Stoker" then
		pin(p.Hammer,p.Grip,73/294,73/276,288/1028,342/580)
	elseif sockets[id] then
		for name,key in d do
			local socket=sockets[id][key]
			if socket then pin(p[name],p.Costume,table.unpack(socket)) end
		end
		if id=="Tracker" then
			if d.Palm=="Palm" then pin(p.Orb,p.Palm,89/384,95/226,145/275,275/389)
			else p.Orb.Visible=false end
		end
	end
end
return function(rig,id)
	local module=script.Parent.Parent[id.."Art"]
	local art=require(module)
	local park=Instance.new("Frame",rig)
	park.Visible=false
	local own=art.actor(park,1,true)
	if not own then return nil end
	local stage=park:FindFirstChildOfClass("Frame")
	stage.Parent=rig
	local constraint=stage:FindFirstChildOfClass("UIAspectRatioConstraint")
	if constraint then constraint:Destroy() end
	if own.sample then
		-- Heroes on a bone rig pose themselves. The parked mount still holds their own clock.
		local parts={}
		for _,p in stage:GetChildren() do
			if p:IsA("ImageLabel") then parts[p.Name]=p end
		end
		return {sample=own.sample,seconds=own.seconds,parts=parts}
	end
	local motion=require(module.Motion)
	local layers,parts,drawings={},{},{}
	for _,p in stage:GetChildren() do
		if p:IsA("ImageLabel") then layers[p.ZIndex]=p parts[p.Name]=p end
	end
	local function sample(name,phase)
		local frames=motion[name]
		local f=math.clamp(phase,0,.999999)*#frames
		local index=math.floor(f)+1
		local nextFrame=frames[index+1] or motion.Idle[1]
		local t=f%1
		for i,v in layers do
			local a=frames[index][i]
			if not a then v.Visible=false continue end
			local b=nextFrame[i] or a
			if (a[1]~=b[1] and v.Name~="Head") or (a[4]<.5)~=(b[4]<.5) then b=a end
			drawings[v.Name]=a[1]
			local r=motion.regions[a[1]]
			v.ImageRectOffset=V(r[1],r[2])
			v.ImageRectSize=V(r[3],r[4])
			v.Position=uv(math.lerp(a[2],b[2],t)/1440,math.lerp(a[3],b[3],t)/1440)
			v.Size=uv(math.lerp(a[4],b[4],t)/1440,math.lerp(a[5],b[5],t)/1440)
			v.Rotation=a[6]+((b[6]-a[6]+180)%360-180)*t
			v.Visible=a[4]>.5 and a[5]>.5
		end
		attach(id,parts,drawings)
	end
	return {sample=sample,parts=parts}
end
