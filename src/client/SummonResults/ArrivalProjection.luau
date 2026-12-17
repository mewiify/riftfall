-- Render the armillary's world-space bearings and particles through a private
-- camera. The UI-only client can suppress the entire workspace render pass.
local P=require(script.Parent.ArrivalPlan)
local F=require(script.Parent.Forge)
local rgb,px,uv=Color3.fromRGB,UDim2.fromOffset,UDim2.fromScale
local V,C,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local e=P.ease
local white=rgb(255,248,221)
local ice=rgb(135,223,255)
local gold=rgb(242,179,84)
local navy=rgb(12,12,39)
local function box(parent,z,color)
	local p=Instance.new("Frame")
	p.BorderSizePixel=0
	p.AnchorPoint=Vector2.new(.5,.5)
	p.BackgroundColor3=color
	p.ZIndex=z
	p.Parent=parent
	return p
end
local function wash(p,colors,angle)
	local g=Instance.new("UIGradient",p)
	local points={}
	for i,c in colors do points[i]=ColorSequenceKeypoint.new((i-1)/(#colors-1),c) end
	g.Color=ColorSequence.new(points)
	g.Rotation=angle
end
local function segment(p,x,y,x2,y2,width)
	local dx,dy=x2-x,y2-y
	p.Position=px((x+x2)/2,(y+y2)/2)
	p.Rotation=math.deg(math.atan2(dy,dx))
	p.Size=px(math.sqrt(dx*dx+dy*dy)+1.2,math.max(.6,width))
end
local function place(p,x,y,w,h,alpha)
	p.Position=px(x,y)
	p.Size=px(w,h)
	if alpha then p.ImageTransparency=1-math.clamp(alpha,0,1) end
end
return function(root,world,cam,plan,bodies,tear,shards,spark,spindle)
	local sky=box(root,0,Color3.new(1,1,1))
	sky.Name="Celestial vault"
	sky.Size=uv(1,1)
	sky.Position=uv(.5,.5)
	wash(sky,{rgb(4,8,28),rgb(23,39,85),rgb(49,52,112),rgb(144,86,133)},90)
	local texture=root.Corona.ImageContent
	local function glow(z,col)
		local im=Instance.new("ImageLabel")
		im.BackgroundTransparency=1
		im.ImageContent=texture
		im.ImageColor3=col
		im.AnchorPoint=Vector2.new(.5,.5)
		im.ZIndex=z
		im.Parent=sky
		return im
	end
	local haze=glow(1,rgb(87,119,226))
	local mist={}
	for i=1,18 do
		local p=glow(1,if i%2==0 then rgb(112,86,194) else rgb(59,169,237))
		p.Rotation=-31+4*sin(i)
		mist[i]=p
	end
	local stars={}
	local rng=Random.new(12)
	for i=1,164 do
		local p=box(sky,2,if i%4==1 then white else ice)
		p.Position=uv(rng:NextNumber(),rng:NextNumber())
		local w=if i%9==1 then 3 else 1.5
		p.Size=px(w,w)
		p.Rotation=45
		p.BackgroundTransparency=rng:NextNumber(.17,.79)
	end
	local islands={}
	for i,m in world["Sunken archipelago"]:GetChildren() do
		if i>5 and i~=7 then continue end
		local model=box(sky,3,navy)
		model.BackgroundTransparency=1
		local color=if i%2==0 then rgb(29,38,83) else rgb(12,22,53)
		for j=-5,5 do
			local rock=box(model,1,color)
			local h=(6-math.abs(j))*.082+rng:NextNumber(.1,.22)
			rock.Position=uv(.5+j*.082,.36+h*.42)
			rock.Size=uv(.127,h)
			rock.Rotation=4*j
			local leaf=box(model,2,rgb(43,80,112))
			leaf.Position=uv(.5+j*.082,.34+rng:NextNumber(-.04,.03))
			leaf.Size=uv(.124,.072)
			leaf.Rotation=22
			if j%3==0 then
				local tree=box(model,2,color)
				tree.Size=uv(.072,rng:NextNumber(.12,.39))
				tree.Position=uv(.5+j*.08,.25)
			end
		end
		local tower=box(model,2,color)
		tower.Position=uv(.45,.16)
		tower.Size=uv(.19,.39)
		local roof=box(model,2,color)
		roof.Size=uv(.21,.21)
		roof.Position=uv(.45,-.04)
		roof.Rotation=45
		local window=box(model,3,gold)
		window.Size=uv(.074,.09)
		window.Position=uv(.45,.067)
		local fall=box(model,4,rgb(97,188,232))
		fall.Position=uv(.34,.85)
		fall.Size=uv(.049,1)
		fall.BackgroundTransparency=.5
		Instance.new("UIGradient",fall).Rotation=90
		fall.UIGradient.Transparency=NumberSequence.new(0,1)
		local pos=m:GetPivot().Position
		islands[i]={model,pos,m:GetScale()}
	end
	local throat=glow(4,ice)
	local orbit={}
	for i=1,40 do
		local p=box(sky,5,ice)
		local ray=glow(5,ice)
		local dot=box(sky,5,white)
		dot.Rotation=45
		orbit[i]={p,ray,dot}
	end
	local bloom=glow(18,white)
	local cross=glow(17,ice)
	local lightning={}
	for i=1,14 do lightning[i]=box(sky,19,white) end
	local core=glow(5,navy)
	local assembly=world["Armillary Gate"]
	local rims={}
	for j,info in {{"Outer bearing","Dark steel rim",26,2.34},{"Ecliptic","Teeth",21.1,.86},{"Inner bearing","Bronze",15.2,.65}} do
		local ring={}
		for i,p in assembly[info[1]][info[2]]:GetChildren() do
			local band=box(sky,6+j,Color3.new(1,1,1))
			wash(band,if j==1 then {gold,rgb(129,74,38),navy,navy,rgb(130,71,42),gold}
				else {white,rgb(180,94,33),gold},90)
			local edge=box(band,2,ice)
			edge.Size=uv(1,.14)
			edge.Position=uv(.5,.86)
			if j==1 then
				local tick=box(band,3,white)
				tick.Position=uv(.5,.47)
				tick.Size=uv(if i%4==0 then .19 else .065,if i%4==0 then .65 else .3)
			end
			ring[i]={p,band,edge}
		end
		rims[j]=ring
	end
	local needles={}
	for i=1,8 do
		local m=assembly["Compass needle "..i]
		local p=box(sky,11,gold)
		p.Rotation=45
		local center=box(p,2,navy)
		center.Size=uv(.76,.76)
		center.Position=uv(.5,.5)
		local gem=box(p,3,ice)
		gem.Size=uv(.45,.45)
		gem.Position=uv(.5,.5)
		local blade=box(sky,10,gold)
		wash(blade,{rgb(142,78,38),white,gold,rgb(143,76,49)},90)
		needles[i]={m,p,blade,glow(12,ice)}
	end
	local function star()
		local p=box(sky,16,white)
		Instance.new("UICorner",p).CornerRadius=UDim.new(1,0)
		return {p,glow(13,ice),glow(14,ice),glow(15,white)}
	end
	for i in plan.all do stars[i]={star(),bodies[i]} end
	local coils={}
	for _,beam in spindle:GetChildren() do
		if beam:IsA("Beam") and #coils<8 then
			local pieces={}
			for j=1,9 do pieces[j]=box(sky,6,ice) end
			table.insert(coils,{beam,pieces})
		end
	end
	local key=star()
	local cracks={}
	for i in tear do cracks[i]={box(sky,20,white),glow(19,gold)} end
	local chips={}
	for i in shards do chips[i]=box(sky,18,if i%3==1 then white else gold) end
	local streaks={}
	for i=1,28 do streaks[i]=glow(12,white) end
	return function(t,shot,u,col)
		local w,h=sky.AbsoluteSize.X,sky.AbsoluteSize.Y
		local focal=h*.5/math.tan(math.rad(cam.FieldOfView*.5))
		local view=cam.CFrame:Inverse()
		local function project(pos)
			local q=view*pos
			local k=focal/math.max(3,-q.Z)
			return w*.5+q.X*k,h*.5-q.Y*k,k
		end
		local x,y,k=project(V(0,850,0))
		place(haze,x,y,w*1.6,h*1.28,.6)
		for i,f in islands do
			local a,b,scale=project(f[2])
			local d=scale*16*f[3]
			place(f[1],a,b,d,d)
		end
		local time=if shot then 3 else t
		local motion=if plan.reduced then 0 elseif shot then u*.23 else math.min(time,3.75)+math.max(0,time-4.09)
		for i,p in mist do
			local a=i*.618%1
			local b=(i*.318)%1
			place(p,w*(a+.032*sin(i+motion)),h*(.77-.6*a+.25*b),h*(.6+.88*b),h*(.15+.52*b),.21)
		end
		local charge=e(.8,2.2,time)
		throat.ImageColor3=col
		place(throat,x,y,74*k,74*k,.31+.39*charge)
		place(core,x,y,55*k,55*k,1)
		local rush=math.max(0,time-4.09)
		local inhale=e(3.27,3.75,time)
		local impact=if time>=4 then 1 else 0
		local angle=motion*.51+charge*.41
		local radius=k*(10.7+sin(motion*2)*.43)*(1-.85*inhale+impact)
		for i,q in orbit do
			local a=i*pi/20+angle
			local b=a+pi/20
			local x1,y1=x+radius*cos(a),y+radius*sin(a)
			local x2,y2=x+radius*cos(b),y+radius*sin(b)
			segment(q[1],x1,y1,x2,y2,k*(if i%5==0 then .12 else .055))
			q[1].BackgroundColor3=col
			q[1].BackgroundTransparency=.57-.28*charge
			local size=radius*(if i%5==0 then .52 else .34)
			q[2].ImageColor3=col
			place(q[2],x1,y1,size,size,.13+.19*charge)
			q[3].BackgroundColor3=if i%5==0 then white else col
			local width=k*(if i%5==0 then .56 else .16)
			place(q[3],x1,y1,width,width)
		end
		bloom.ImageColor3=col
		place(bloom,x,y,52*k,60*k,.16*charge+.68*impact)
		cross.ImageColor3=white
		place(cross,x,y,81*k,k*(.5+2*impact),.45*charge+.4*impact)
		for i,p in lightning do
			p.Visible=impact>0
			if impact==0 then continue end
			local a=i*2.4
			local r1=if i%2==0 then 7 else 0
			local r2=r1+7+4*sin(i*49)
			local b=a+.36*cos(i)
			segment(p,x+k*r1*cos(a),y+k*r1*sin(a),x+k*r2*cos(b),y+k*r2*sin(b),k*.068)
			p.BackgroundTransparency=.32
		end
		local broken=if shot and shot.myth and not plan.reduced then e(.44,.9,u)*(1-e(2.98,3.4,u)) else 0
		for j,ring in rims do
			local on=time>=.8+.44*(j-1)
			local tint=if not on then navy elseif time<2.2 then gold else col
			for i,q in ring do
				local p,band,edge=q[1],q[2],q[3]
				local delta=p.CFrame.RightVector*(p.Size.X*.501)
				local a,b,z=project(p.Position-delta)
				local c,d=project(p.Position+delta)
				segment(band,a,b,c,d,p.Size.Y*z)
				edge.BackgroundColor3=tint
				band.BackgroundColor3=if on then Color3.new(1,1,1):Lerp(rgb(146,149,168),broken) else rgb(102,111,144)
			end
		end
		for i,q in needles do
			local cf=q[1]:GetPivot()
			local a,b,scale=project(cf.Position)
			local c,d=project(cf.Position+cf.UpVector*(if i%2==0 then 7.8 else 5))
			local width=scale*(if i%2==0 then 2.57 else 1.8)
			place(q[2],a,b,width,width)
			segment(q[3],a,b,c,d,width*.37)
			q[2].Rotation=q[3].Rotation+45
			q[4].ImageColor3=col
			place(q[4],a,b,width*5,width*5,.41+.5*charge)
		end
		local function drawStar(set,pos,r,tint)
			local a,b,z=project(pos)
			local s=z*r
			set[1].BackgroundColor3=tint:Lerp(white,.79)
			set[2].ImageColor3=tint
			set[3].ImageColor3=tint
			place(set[1],a,b,1.34*s,1.34*s)
			place(set[2],a,b,11*s,11*s,.8)
			place(set[3],a,b,5*s,5*s,1)
			place(set[4],a,b,12*s,.31*s,.96)
		end
		drawStar(key,spark.Position,if shot then 0 else .42*(1-spark.Transparency),ice)
		for _,q in stars do
			local m=q[2]
			drawStar(q[1],m.pos,if shot or time>=3.74 then 0 else m.radius,m.color)
		end
		for i,coil in coils do
			local beam=coil[1]
			local p0=beam.Attachment0.WorldPosition
			local p1=p0+beam.Attachment0.WorldAxis*beam.CurveSize0
			local p3=beam.Attachment1.WorldPosition
			local p2=p3-beam.Attachment1.WorldAxis*beam.CurveSize1
			local a,b=project(p0)
			for j,p in coil[2] do
				p.Visible=not shot and time>1.4 and time<4.34
				if not p.Visible then continue end
				local v=j/9
				local q=1-v
				local c,d=project(p0*q^3+3*p1*q*q*v+3*p2*q*v*v+p3*v^3)
				segment(p,a,b,c,d,k*(.024+.047*inhale))
				p.BackgroundColor3=if i%2==0 then col else white
				p.BackgroundTransparency=1-e(1.4,2.3,time)*(.13+.46*inhale)*(1-.58*v)
				a,b=c,d
			end
		end
		local hit=not shot and time>=4
		for i,q in cracks do
			local p=tear[i][1]
			local off=p.CFrame.LookVector*p.Size.Z*.5
			local a,b,z=project(p.Position-off)
			local c,d=project(p.Position+off)
			q[1].Visible=hit
			q[2].Visible=hit
			if not hit then continue end
			segment(q[1],a,b,c,d,z*math.min(1.45,p.Size.X))
			segment(q[2],a,b,c,d,z*(p.Size.X*3+6))
			q[2].ImageColor3=col
			q[2].Size+=px(z*6,0)
		end
		for i,p in chips do
			p.Visible=hit
			if hit then
				local a,b,z=project(shards[i].Position)
				local size=shards[i].Size
				place(p,a,b,z*size.X*.65,z*size.Z*.71)
				p.Rotation=math.deg(i*2.4+rush*4)
				p.BackgroundColor3=if i%3==0 then white else col
			end
		end
		for i,p in streaks do
			local a=i*2.4
			local r=(.17+.53*((i*.71)%1))*(1-.87*e(3.28,3.75,time)+rush*4)
			local len=h*(.08+.45*e(3.27,3.66,time))
			p.Rotation=math.deg(a)
			p.ImageColor3=if i%2==0 then white else col
			place(p,x+cos(a)*r*h,y+sin(a)*r*h,len,h*.006,if shot then 0 else .78*e(3.16,3.5,time))
		end
	end
end
