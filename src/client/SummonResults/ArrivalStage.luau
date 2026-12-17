local P=require(script.Parent.ArrivalPlan)
local UI=require(script.Parent.Parent.UIKit)
local e=P.ease
local rgb,xy,px,uv=Color3.fromRGB,Vector2.new,UDim2.fromOffset,UDim2.fromScale
local sin,cos,pi=math.sin,math.cos,math.pi
local ice=rgb(140,224,255)
local white,ink,ivory=rgb(255,255,255),rgb(10,9,30),rgb(255,242,202)
local function box(parent,name,z,class)
	local f=Instance.new(class or "Frame")
	f.Name=name
	f.BackgroundTransparency=1
	f.BorderSizePixel=0
	f.AnchorPoint=xy(.5,.5)
	f.Position=uv(.5,.5)
	f.Size=uv(1,1)
	f.ZIndex=z
	f.Parent=parent
	return f
end
local function title(p,name,z,font)
	local f=box(p,name,z,"TextLabel")
	f.Text=name
	f.TextColor3=ivory
	f.TextScaled=true
	f.Font=font or Enum.Font.GothamBold
	return f
end
local function icon(p,id,z)
	local f=UI.icon(id,{ZIndex=z})
	f.AnchorPoint=xy(.5,.5)
	f.Position=uv(.5,.5)
	f.Parent=p
	return f
end
local function circle(p,name,z)
	local f=box(p,name,z)
	Instance.new("UICorner",f).CornerRadius=UDim.new(1,0)
	local stroke=Instance.new("UIStroke",f)
	stroke.Color=ivory
	return f,stroke
end
local function glowTexture(own)
	local size=xy(128,128)
	local im=game.AssetService:CreateEditableImage({Size=size})
	if not im then return nil end
	own(function() im:Destroy() end)
	local data=buffer.create(128*128*4)
	for y=0,127 do
		for x=0,127 do
			local r=math.sqrt((x-63.5)^2+(y-63.5)^2)/64
			local a=math.max(0,1-r^1.4)^3
			buffer.writeu32(data,4*(x+128*y),16777215+16777216*math.floor(255*a))
		end
	end
	im:WritePixelsBuffer(Vector2.zero,size,data)
	return Content.fromObject(im)
end
local function hero(root,v)
	local stage=box(root,v.id,6)
	local rig=box(stage,"Actor",4)
	local actor
	if v.spec then
		actor=require(script.Parent.ArrivalPuppet)(rig,v.id)
	end
	if not actor then
		local seal,stroke=circle(rig,"Seal",1)
		seal.Size=uv(.48,.48)
		seal.BackgroundColor3=ink
		seal.BackgroundTransparency=.06
		stroke.Color=v.color
		stroke.Thickness=3
		local gem=icon(rig,v.tier,2)
		gem.Size=uv(.46,.46)
		local mark=icon(rig,if UI.hasIcon(v.passive) then v.passive else "Passive",3)
		mark.Size=uv(.22,.22)
		mark.Position=uv(.5,.57)
	end
	local images={}
	for _,p in rig:GetDescendants() do
		if p:IsA("ImageLabel") then table.insert(images,p) end
	end
	local name=title(stage,string.upper(v.name),2,Enum.Font.Garamond)
	name.TextScaled=false
	name.TextSize=96
	name.TextStrokeColor3=ink
	name.TextStrokeTransparency=.78
	local posterScale=Instance.new("UIScale",name)
	local shine=Instance.new("UIGradient",name)
	shine.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,v.color),ColorSequenceKeypoint.new(.42,v.color),
		ColorSequenceKeypoint.new(.5,white),ColorSequenceKeypoint.new(.58,v.color),ColorSequenceKeypoint.new(1,v.color)})
	shine.Rotation=16
	local line=title(stage,v.name,8)
	line.TextStrokeColor3=ink
	line.TextStrokeTransparency=.25
	local rarity=title(stage,string.upper(v.tier),8)
	rarity.TextColor3=v.color:Lerp(white,.37)
	local gems={}
	for i=1,v.rank do gems[i]=icon(stage,v.tier,7) end
	local badge=title(stage,"NEW",8)
	badge.BackgroundColor3=ivory
	badge.TextColor3=ink
	Instance.new("UICorner",badge).CornerRadius=UDim.new(.15,0)
	stage.Visible=false
	return function(w,h,t,reduced)
		stage.Visible=t~=nil
		if not t then return end
		local s=math.min(w*(if v.id=="FrostKnight" or v.id=="Acrobat" or v.id=="Beekeeper" then .82 else .96),h)
		local a=t-v.hit
		local b=t-v.title
		local dip=if reduced then 0 else e(-.24,-.02,a)*(1-e(.085,.22,a))
		local push=if reduced then 1 else e(v.start,v.hit,t)
		local settle=if reduced then 0 else e(.09,.25,a)*(1-e(.25,.55,a))
		local close=v.full and not reduced and a>=.95 and a<1.65 and actor
		local beat=if reduced then 0 else sin(pi*e(.67,1.42,b))
		local fit=if v.id=="Stoker" then .81 elseif v.id=="StormCaller" or v.id=="FrostKnight" then .91 else 1
		local zoom=(1.025+.055*push+.026*settle-.154*e(-.17,.3,b))*fit
		local height=s*zoom
		local cx,cy=w*.5,h*.47+s*(.024*(1-push)+dip*.042-.012*settle-.064*e(-.15,.3,b))
		if close then
			height=math.min(h,w*1.18)*(v.spec[6]+.12*e(.95,1.65,a))
			cx=w*.5+height*(.5-v.spec[4]/1440)
			cy=h*.345+height*(.5-v.spec[5]/1440)
		end
		rig.Position=px(cx,cy)
		rig.Size=px(height*(1+dip*.032),height*(1-dip*.08))
		rig.Visible=t>=v.start
		local duration=if v.quick then .54 elseif v.full then .86 else .93
		if actor then
			local motion=v.spec[7]
			local phase=(a-.09)/duration
			if phase>=0 and phase<1 and not reduced then
				actor.sample(v.spec[1],phase)
			else
				actor.sample("Idle",if reduced then 0 elseif phase>=1 then ((a-.09-duration)/2.4+beat*.08)%1 else (math.min(a,0)/2.4)%1)
			end
			local parts=actor.parts
			if beat>0 and parts.Head then
				local nod=if motion=="bow" then 4 elseif motion=="twirl" then -4 else 2
				rig.Rotation=nod*beat
				if motion=="puff" then
					for key,p in parts do
						if key=="Palm" then
							local factor=1+.29*beat
							p.Size=uv(p.Size.X.Scale*factor,p.Size.Y.Scale*factor)
							p.Position+=uv(0,-.015*beat)
						end
					end
				end
			else rig.Rotation=0 end
		end
		for _,p in images do
			local lag=math.clamp(1-p.Position.Y.Scale,0,1)*.1
			local value=if reduced then 1 else e(lag,lag+.055,a)
			p.ImageColor3=Color3.new(value,value,value)
			p.ImageTransparency=if reduced then 1-e(0,.52,t) else 1-e(v.start,v.start+.09,t)
		end
		local bounce=if reduced then 1 else 1.2-.24*e(0,.17,b)+.04*e(.17,.3,b)
		name.Visible=b>=0
		name.TextStrokeTransparency=1-.38*e(0,.12,b)
		name.Position=uv(.5,.414)
		local width=math.min(w*.95,h*2.2)
		posterScale.Scale=width*bounce/(math.max(4,#v.name)*63)
		name.Size=px(math.max(4,#v.name)*63,126)
		name.TextTransparency=1-.86*e(0,if reduced then .32 else .075,b)
		shine.Offset=xy(-1+2*e(.16,.87,b),0)
		local alpha=e(.03,if reduced then .35 else .19,b)
		local size=math.min(h,w*1.42)
		local row=h*.814
		line.Position=px(w*.5,row)
		line.Size=px(math.min(w*.71,size*.65),size*.066)
		line.TextTransparency=1-alpha
		line.TextStrokeTransparency=1-.7*alpha
		rarity.Size=px(size*.28,size*.029)
		rarity.Position=px(w*.5,row+size*.059)
		rarity.TextTransparency=1-alpha
		badge.Visible=v.fresh and b>=.13
		badge.Size=px(size*.083,size*.031)
		badge.Position=px(w*.5+size*.154,row+size*.059)
		badge.BackgroundTransparency=1-alpha
		badge.TextTransparency=1-alpha
		for j,g in gems do
			local dt=b-.09*j
			local k=if reduced then alpha else 1.32*e(0,.12,dt)-.32*e(.12,.24,dt)
			g.Size=px(size*.057*k,size*.057*k)
			g.Position=px(w*.5+(j-(v.rank+1)*.5)*size*.058,row+size*.113)
		end
	end
end
return function(root,plan,own)
	local texture=glowTexture(own)
	local function glow(p,name,z)
		local f=box(p,name,z,"ImageLabel")
		if texture then f.ImageContent=texture else f.Image="rbxasset://textures/particles/sparkles_main.dds" end
		return f
	end
	local shade=box(root,"Night",1)
	shade.BackgroundColor3=rgb(6,5,22)
	local halo=glow(root,"Corona",2)
	local core=glow(root,"Iris",3)
	local flare=glow(root,"Light",4)
	local column=box(root,"Card light",5)
	column.BackgroundColor3=ivory
	local fade=Instance.new("UIGradient",column)
	fade.Rotation=90
	fade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.79),NumberSequenceKeypoint.new(.45,.1),NumberSequenceKeypoint.new(1,.7)})
	local edge=Instance.new("UIStroke",column)
	edge.Color=ivory
	local effects=require(script.Parent.ArrivalFX)(root,box,glow,circle)
	local wave,stroke=circle(root,"Impact",5)
	local rays,dust={},{}
	for i=1,19 do rays[i]=glow(root,"Shaft",3) end
	for i=1,36 do dust[i]=box(root,"Ember",if i%4==0 then 8 else 5) end
	local shots={}
	for _,v in plan.shots do shots[v]=hero(root,v) end
	local flash=box(root,"Exposure",10)
	flash.BackgroundColor3=rgb(255,250,239)
	return function(t,v,u,dark,fill)
		local w,h=math.max(1,root.AbsoluteSize.X),math.max(1,root.AbsoluteSize.Y)
		local s=math.min(h,w*1.04)
		local reduced=plan.reduced
		for shot,draw in shots do draw(w,h,if v==shot then u else nil,reduced) end
		local a=if v then u-v.hit else t-4
		local k=if v then e(v.start-.06,v.start+.24,u) else 0
		local power=if reduced then 0 else e(0,.09,a)*(1-e(.13,.75,a))
		local fold=if v and not reduced then e(v.duration-.28,v.duration,u) else 0
		local col=if v then (if v.myth and not reduced then v.color:Lerp(rgb(191,199,218),.92*e(.33,.92,u)*(1-e(2.99,3.26,u))) else v.color) elseif t>=4 then plan.lead.color else ice
		local y=h*(.47-.044*k)
		column.Visible=fold>0
		column.Size=px((.65-.43*fold)*s,.76*s)
		column.BackgroundTransparency=1-.91*fold
		edge.Transparency=1-fold
		effects(w,h,s,v,u,a,fold,reduced)
		if v then
			dark=if reduced then .63 else 1-.27*k+.13*fold
			fill=if reduced then 0 else .55*e(0,.035,a)*(1-e(.04,.18,a))
		end
		shade.BackgroundTransparency=1-dark
		flash.BackgroundTransparency=1-fill
		halo.Visible=v~=nil
		halo.ImageColor3=col or white
		halo.ImageTransparency=1-.94*k
		halo.Size=px(s*(1.85+power-.99*fold),s*(1.73+power))
		halo.Position=px(w*.5,y)
		core.Visible=v~=nil
		core.ImageColor3=ivory
		core.ImageTransparency=1-k*.93
		core.Position=halo.Position
		core.Size=px(s*(1.01-.72*fold),s*1.37)
		flare.Visible=v~=nil
		flare.Position=halo.Position
		flare.ImageTransparency=1-k*.78
		flare.Size=px(s*(.24+.34*power),s*2.1)
		wave.Visible=power>0
		local radius=s*(.26+1.32*e(0,.69,a))
		wave.Position=halo.Position
		wave.Size=px(radius,radius)
		stroke.Thickness=math.max(1,s*.009*power)
		stroke.Transparency=1-.9*power
		for i,r in rays do
			r.Visible=k>0
			if k<=0 then continue end
			local theta=i*2.4+(if reduced then 0 else .11*u)+.18*sin(i)
			local length=s*(.9+.32*cos(i*7)+power)
			r.Position=px(w*.5+cos(theta)*length*.45,y+sin(theta)*length*.45)
			r.Rotation=if v.full and a>=.95 and a<1.65 then -22 else math.deg(theta)
			r.Size=px(length,s*(.032+.09*(i%4)+.13*power))
			r.ImageColor3=if i%3==0 then ivory else col
			r.ImageTransparency=1-k*(.21+.3*power)*(1-fold)
		end
		for i,p in dust do
			p.Visible=not reduced
			local angle=i*2.4
			local speed=.045+.042*(i%4)
			local q=(i*.618+t*speed)%1
			local d=if v then 1 else 1-.97*e(3.27,3.75,t)+e(4.09,4.5,t)
			local x=w*(.5+.49*sin(angle)*d)
			local yy=h*(.5+(.5-q)*d)
			local width=s*(.002+.0015*(i%4))
			p.Position=px(x,yy)
			p.Size=px(width,width*(1.68+power*6))
			p.Rotation=40+25*sin(i+t)
			p.BackgroundColor3=if i%2==0 then ivory else col or white
			p.BackgroundTransparency=1-sin(q*pi)^2*(if v then .72 else .45)*d^.5
		end
	end
end
