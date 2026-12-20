-- The hero reveals: silhouette, impact, signature move, close-up, name plate, then a closing card of light.
local P=require(script.Parent.ArrivalPlan)
local UI=require(script.Parent.Parent.UIKit)
local SketchCard=require(script.Parent.Parent.SketchCard)
local sheet=require(script.Parent.SheetIndex)
local art=require(script.Parent.GateArt)
local element=require(script.Parent.ArrivalFX)
local e=P.ease
local rgb,xy,px,uv=Color3.fromRGB,Vector2.new,UDim2.fromOffset,UDim2.fromScale
local sin,cos,pi=math.sin,math.cos,math.pi
local white,ink,ivory,paper=rgb(255,255,255),rgb(9,9,34),rgb(255,242,202),rgb(255,250,239)
local serif=Font.new(Font.fromEnum(Enum.Font.Garamond).Family,Enum.FontWeight.Bold)
-- Backdrop and backlight for each rarity
local AIR={
	Common={rgb(40,50,92),rgb(140,165,225)},Rare={rgb(12,44,104),rgb(40,140,255)},Epic={rgb(48,20,104),rgb(160,70,255)},
	Legendary={rgb(96,30,52),rgb(255,140,36)},Mythic={rgb(92,12,62),rgb(255,56,110)},
}
local function box(parent,name,class)
	local f=Instance.new(class or "Frame")
	f.Name=name
	f.BackgroundTransparency=1
	f.BorderSizePixel=0
	f.AnchorPoint=xy(.5,.5)
	f.Position=uv(.5,.5)
	f.Size=uv(1,1)
	f.Parent=parent
	return f
end
local function write(parent,name,text,size)
	local f=box(parent,name,"TextLabel")
	f.Text=text
	f.TextColor3=ivory
	f.TextSize=size
	f.Font=Enum.Font.BuilderSansBold
	return f
end
local function icon(parent,id,z)
	local f=UI.icon(id,{ZIndex=z})
	f.AnchorPoint=xy(.5,.5)
	f.Position=uv(.5,.5)
	f.Parent=parent
	return f
end
local HeroArt=require(script.Parent.Parent.HeroArt)
-- The hand-posed summon puppet only fits a hero whose battle art is still its own <Hero>Art module.
-- When newer art replaced it (ShortlistArt), the old module is outdated and must not be shown.
local function posable(id)
	local module=script.Parent.Parent:FindFirstChild(id.."Art")
	if not module or not HeroArt[id] then return false end
	local ok,own=pcall(require,module)
	return ok and own==HeroArt[id]
end
local function hero(root,v)
	local rig=box(root,v.id)
	local actor
	if v.spec and posable(v.id) then actor=require(script.Parent.ArrivalPuppet)(rig,v.id) end
	-- Every other hero with battle art stands up full body, exactly as in battle (idle loop).
	-- Drawn in a group so the reveal can fade and light it as one piece.
	local body,bodyGroup=nil,nil
	local unit=HeroArt[v.id]
	if not actor and unit and unit.ready~=false and unit.actor then
		bodyGroup=Instance.new("CanvasGroup")
		bodyGroup.Name="UnitGroup"
		bodyGroup.BackgroundTransparency=1
		bodyGroup.AnchorPoint=xy(.5,.5)
		bodyGroup.Position=uv(.5,.5)
		bodyGroup.Size=uv(1,1)
		bodyGroup.ZIndex=2
		bodyGroup.Parent=rig
		local ok,made=pcall(unit.actor,bodyGroup,1)
		if ok and made then body=made else bodyGroup:Destroy() bodyGroup=nil end
	end
	-- Heroes with card art but no battle art yet show the same portrait as the results
	-- screen ("Reveal<id>" in the summon sheet), so new art appears the moment it is added.
	local portrait=false
	if not actor and not body and sheet.Rects["Reveal"..v.id] then
		local ok,rewards=pcall(require,script.Parent)
		if ok and rewards and rewards.picture then
			local card=rewards.picture(rig,"Reveal"..v.id,0,0,160,505,2)
			card.AnchorPoint=xy(.5,.5)
			card.Position=uv(.5,.5)
			card.Size=uv(.95*160/505,.95) -- the card's own shape, 95% of the (square) rig's height
			portrait=true
		end
	end
	-- Heroes without any art get a pencil sketch card with an "Art coming" tag.
	-- It is drawn once at 300 x 440 and scaled with the rig every frame.
	local sketch,sketchFit
	if not actor and not body and not portrait then
		sketch=Instance.new("CanvasGroup")
		sketch.Name="SketchGroup"
		sketch.BackgroundTransparency=1
		sketch.Size=uv(1,1)
		sketch.ZIndex=2
		sketch.Parent=rig
		local inner=box(sketch,"SketchFit")
		inner.AnchorPoint=xy(.5,.5)
		inner.Position=uv(.5,.5)
		inner.Size=px(300,440)
		sketchFit=Instance.new("UIScale",inner)
		SketchCard.draw(inner,v.tier,{w=300,h=440,z=2})
	end
	local images={}
	for _,p in rig:GetDescendants() do
		if p:IsA("ImageLabel") and not (bodyGroup and p:IsDescendantOf(bodyGroup)) then table.insert(images,p) end
	end
	-- The name, large and quiet, behind the hero
	local poster=write(root,"Poster",string.upper(v.name),96)
	poster.FontFace=serif
	poster.TextColor3=white
	local posterScale=Instance.new("UIScale",poster)
	local shine=Instance.new("UIGradient",poster)
	local tone=v.color:Lerp(white,.5)
	shine.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,tone),ColorSequenceKeypoint.new(.42,tone),
		ColorSequenceKeypoint.new(.5,white),ColorSequenceKeypoint.new(.58,tone),ColorSequenceKeypoint.new(1,tone)})
	shine.Rotation=16
	local letters=math.max(5,#v.name)
	-- Name plate
	local shadow=box(root,"Plate shadow")
	shadow.AnchorPoint=xy(.5,0)
	shadow.BackgroundColor3=ink
	local shadowFade=Instance.new("UIGradient",shadow)
	shadowFade.Rotation=90
	shadowFade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.5,.3),NumberSequenceKeypoint.new(1,.06)})
	local plate=box(root,"Plate")
	plate.Size=px(880,200)
	local plateScale=Instance.new("UIScale",plate)
	local name=write(plate,"Name",v.name,78)
	name.FontFace=serif
	name.TextColor3=rgb(255,246,223)
	name.AutomaticSize=Enum.AutomaticSize.X
	name.Size=px(0,84)
	name.TextStrokeColor3=ink
	local badge=write(plate,"NEW","NEW",17) -- above the name, so it never covers a long one
	badge.AnchorPoint=xy(.5,.5)
	badge.Size=px(84,32)
	if v.spare and not v.fresh then -- a spare copy of a max-star hero turned into Rift Cores
		badge.Text="+"..v.spare.." Rift Cores (spare copy)"
		badge.Size=px(330,32)
	end
	badge.BackgroundColor3=rgb(255,224,150)
	badge.TextColor3=rgb(30,24,60)
	Instance.new("UICorner",badge).CornerRadius=UDim.new(0,7)
	local rarity=write(plate,"Rarity",string.upper(v.tier),21)
	rarity.TextColor3=v.color:Lerp(white,.42)
	rarity.Position=uv(.5,.5)+px(0,36)
	rarity.Size=px(260,26)
	local trim=v.color:Lerp(white,.38)
	local rules={}
	for i,side in {-1,1} do
		local line=box(plate,"Rule")
		line.AnchorPoint=xy(if side<0 then 1 else 0,.5)
		line.BackgroundColor3=trim
		line.Position=uv(.5,.5)+px(side*134,36)
		local g=Instance.new("UIGradient",line)
		g.Transparency=if side<0 then NumberSequence.new(1,0) else NumberSequence.new(0,1)
		local dot=art.image("Dia")
		dot.ImageColor3=trim
		dot.Position=uv(.5,.5)+px(side*124,36)
		dot.Size=px(13,13)
		dot.Parent=plate
		rules[i]={line,dot}
	end
	local gems={}
	for i=1,v.rank do gems[i]=icon(plate,v.tier,2) end
	local all={rig,poster,shadow,plate}
	for _,o in all do o.Visible=false end
	-- Riftwalker brings his own summon: a needle sews a tarot card out of the dark, it tears, and he walks out.
	local cutscene=nil
	if v.id=="Riftwalker" then
		local module=script.Parent.Parent:FindFirstChild("RiftwalkerArt")
		local ok,rift=pcall(require,module)
		if ok and rift and rift.motion and rift.summon then cutscene={art=rift} end
	end
	-- The cutscene's own clock runs until its stop() is called. The host stops it when it goes,
	-- also when Skip, a tap past the last hero or closing the screen destroys the whole stage.
	local function endCutscene()
		local host=cutscene and cutscene.host
		if host then
			cutscene.host=nil
			host:Destroy()
		end
	end
	local H={canClose=actor~=nil}
	function H.hide() for _,o in all do o.Visible=false end endCutscene() end
	function H.destroy() for _,o in all do o:Destroy() end endCutscene() end
	function H.poster(L,b,fold,reduced)
		poster.Visible=b>=0 and fold<1
		if not poster.Visible then return end
		L.place(poster)
		local wide=math.min(1500,L.hw*1.9)*L.k
		posterScale.Scale=wide/(letters*80)*(if reduced then 1 else 1.14-.14*e(0,.24,b))
		poster.Size=px(letters*80,126)
		poster.Position=L.at(800,390)
		poster.TextTransparency=1-.3*e(0,if reduced then .32 else .12,b)*(1-fold)
		shine.Offset=xy(-1+2*e(.1,1,b),0)
	end
	function H.body(L,u,a,b,fold,reduced)
		if cutscene and not reduced then
			rig.Visible=false
			if fold>=1 then endCutscene() return false end
			cutscene.u=u
			if not cutscene.host then
				local host=box(root,"RiftwalkerSummon")
				host.AnchorPoint=xy(0,0)
				host.Position=uv(0,0)
				host.ClipsDescendants=true
				cutscene.host=host
				local stop=cutscene.art.summon(host,1,function() return cutscene.u end)
				host.Destroying:Once(function()
					local ok,err=pcall(stop)
					if not ok then warn(err) end
				end)
			end
			cutscene.u=u
			L.place(cutscene.host)
			return false
		end
		rig.Visible=u>=v.start and fold<1
		if not rig.Visible then return false end
		L.place(rig)
		local wide=v.id=="FrostKnight" or v.id=="Acrobat" or v.id=="Beekeeper"
		local s=math.min(L.hw*2*(if wide then .82 else .96),900)
		local dip=if reduced then 0 else e(-.24,-.02,a)*(1-e(.085,.22,a))
		local rise=if reduced then 1 else e(v.start,v.hit,u)
		local settle=if reduced then 0 else e(.09,.25,a)*(1-e(.25,.55,a))
		local close=v.full and not reduced and a>=.95 and a<1.65 and actor~=nil
		local beat=if reduced then 0 else sin(pi*e(.67,1.42,b))
		local fit=if v.id=="Stoker" then .81 elseif v.id=="StormCaller" or v.id=="FrostKnight" then .91 else 1
		local height=s*(1.045+.055*rise+.026*settle-.13*e(-.17,.3,b))*fit
		local x,y=800,450+s*(.024*(1-rise)+dip*.042-.012*settle-.058*e(-.15,.3,b))
		if close then
			-- Closer, but not past what the drawings can hold
			local q=e(.95,1.65,a)
			height=math.min(900,L.hw*2*1.18)*(v.spec[6]*.75+.07*q)
			x=800+height*(.5-v.spec[4]/1440)+12*(q-.5)
			y=387+height*(.5-v.spec[5]/1440)
		end
		rig.Position=L.at(x,y)
		rig.Size=px(height*(1+dip*.03)*L.k,height*(1-dip*.07)*L.k)
		if actor then
			local quiet=v.spec[7]
			local idle=if actor.seconds then actor.seconds("Idle") else 2.4
			local length=if actor.seconds then actor.seconds(v.spec[1]) elseif v.quick then .54 elseif v.full then .86 else .93
			local phase=(a-.09)/length
			if phase>=0 and phase<1 and not reduced then
				actor.sample(v.spec[1],phase)
			else
				actor.sample("Idle",if reduced then 0 elseif phase>=1 then ((a-.09-length)/idle+beat*.08)%1 else (math.min(a,0)/idle)%1)
			end
			rig.Rotation=if beat>0 and actor.parts.Head then (if quiet=="bow" then 4 elseif quiet=="twirl" then -4 else 2)*beat else 0
			local palm=actor.parts.Palm
			if quiet=="puff" and beat>0 and palm then
				palm.Size=uv(palm.Size.X.Scale*(1+.29*beat),palm.Size.Y.Scale*(1+.29*beat))
				palm.Position+=uv(0,-.015*beat)
			end
		end
		local shown=(if reduced then e(0,.52,u) else e(v.start,v.start+.14,u))*(1-fold)
		if sketch then
			sketchFit.Scale=height*L.k*.8/440
			sketch.GroupTransparency=1-shown
		end
		if bodyGroup then -- dark silhouette first, lit from the feet up after the hit, like the puppets
			local value=if reduced then 1 else e(.05,.15,a)
			bodyGroup.GroupColor3=Color3.new(value,value,value)
			bodyGroup.GroupTransparency=1-shown
		end
		for _,p in images do
			local lag=math.clamp(1-p.Position.Y.Scale,0,1)*.1
			local value=if reduced then 1 else e(lag,lag+.1,a)
			p.ImageColor3=Color3.new(value,value,value)
			p.ImageTransparency=1-shown
		end
		return close
	end
	function H.plate(L,b,fold,reduced)
		local alpha=e(.03,if reduced then .35 else .24,b)*(1-fold)
		plate.Visible=alpha>0
		shadow.Visible=alpha>0
		if alpha<=0 then return end
		L.place(shadow)
		shadow.BackgroundTransparency=1-alpha
		shadow.Position=L.at(800,570)
		shadow.Size=px(L.w,math.max(0,L.h-shadow.Position.Y.Offset)+1)
		L.place(plate)
		plateScale.Scale=L.k
		plate.Position=L.at(800,750)
		local drop=if reduced then 0 else 16*(1-e(0,.35,b))
		name.Position=uv(.5,.5)+px(0,-24+drop)
		name.TextTransparency=1-alpha
		name.TextStrokeTransparency=1-.45*alpha
		rarity.TextTransparency=1-alpha
		badge.Visible=(v.fresh or v.spare~=nil) and b>=.13
		badge.Position=uv(.5,.5)+px(0,-86+drop)
		local pop=if reduced then alpha else e(.13,.3,b)*(1-fold)
		badge.BackgroundTransparency=1-pop
		badge.TextTransparency=1-pop
		for _,r in rules do
			r[1].Size=px(230*(if reduced then 1 else e(.08,.5,b)),2)
			r[1].BackgroundTransparency=1-alpha
			r[2].ImageTransparency=1-alpha
		end
		for j,g in gems do
			local dt=b-.09*j
			local grow=if reduced then alpha else 1.25*e(0,.12,dt)-.25*e(.12,.26,dt)
			g.Size=px(54*grow,54*grow)
			g.Position=uv(.5,.5)+px((j-(v.rank+1)*.5)*54,88)
			g.ImageTransparency=fold
			if not reduced and dt>0 and dt<.4 then
				L.draw("Star",800+(j-(v.rank+1)*.5)*54,838,120,120,0,(1-e(.05,.4,dt))*.9*(1-fold),v.color:Lerp(white,.6))
			end
		end
	end
	return H
end
return function(root,plan,L)
	-- A ten pull reveals ten heroes. Only the current and the next one exist at a time.
	local heroes={}
	local function ready(v)
		local H=heroes[v]
		if not H then H=hero(root,v) heroes[v]=H end
		return H
	end
	ready(plan.shots[1])
	local draw=L.draw
	local shown
	return function(t,v,u)
		local H=ready(v)
		if shown~=H then
			if shown then shown.hide() end
			shown=H
			for other,old in heroes do
				if other.n~=v.n and other.n~=v.n+1 then old.destroy() heroes[other]=nil end
			end
		end
		local following=plan.shots[v.n+1]
		if following and u>.3 then ready(following) end
		local reduced=plan.reduced
		local a,b=u-v.hit,u-v.title
		local k=e(v.start-.06,v.start+.24,u)
		local power=if reduced then 0 else e(0,.09,a)*(1-e(.13,.75,a))
		local fold=if reduced then 0 else e(v.duration-.28,v.duration,u)
		local lit=e(0,.2,a)
		local col=v.color
		local accent=if v.spec then v.spec[3] else col
		local air=AIR[v.tier]
		local spin=if reduced then 0 else u
		local y=450-27-39.6*k
		local close=v.full and not reduced and a>=.95 and a<1.65 and v.spec~=nil and H.canClose

		L.sky(1.3+.05*e(0,v.duration,spin)+(if close then .5 else 0),sin(t*.5)*(if reduced then 0 else 8),40)
		L.fill(air[1],.66)
		draw("Glow",800,y,math.max(2100,L.hw*2.4),math.max(1750,L.hh*2.2),0,.95*k,air[2])
		if v.myth and not reduced then
			-- Mythic only: the gate breaks apart and hangs in the air until the reveal
			L.fill(rgb(9,9,30),.6*e(.44,.9,u)*(1-e(2.98,3.2,u)))
			local away=1+.16*e(.9,3,u)+2.6*e(2.96,3.35,u)
			local alpha=e(.4,.75,u)*(1-e(3.02,3.3,u))
			for i=0,7 do
				local an=i*pi/4+.39+u*.05
				local r=(330+150*e(.44,1.1,u))*away
				local h=if i%2==1 then 250 else 190
				draw("Needle",800+cos(an)*r*1.35,y+sin(an)*r*.92,h*.387,h,an+1.57+.5*sin(i*9)+u*(if i%2==1 then .16 else -.13),alpha)
			end
			for i=0,19 do
				local an=i*2.4
				local r=(230+260*((i*.618)%1)+120*e(.44,1.1,u))*away
				local z=20+10*(i%4)
				local long=i%2==1
				draw(if long then "Shard0" else "Shard1",800+cos(an)*r*1.4,y+sin(an)*r*.9,z,z*(if long then 1.83 else 1),an+u*(if long then .5 else -.4),alpha,
					if i%3==0 then col:Lerp(white,.5) else rgb(255,214,130))
			end
		end
		local soft=col:Lerp(white,.55)
		draw("Rays",800,y,2500+500*power,2500+500*power,.1*spin+v.i,k*(.4+.45*power),soft)
		draw("Rays",800,y,2000,2000,-.08*spin+1.4,k*.3,ivory)
		-- Bright behind the silhouette, calm after the reveal
		draw("Glow",800,y,1150,1080,0,k*(1-.5*lit),col:Lerp(white,.78))
		local seal=(760+90*e(v.start,v.hit,u)+60*power)*(if close then 1.9 else 1)
		draw("Seal",800,y,seal,seal,.16*spin+.3,k*(.5+.4*power-.12*lit),soft)
		draw("OuterLit",800,y,seal*1.36,seal*1.36,-.07*spin,k*.42,col:Lerp(white,.4))
		local gather=if reduced then 0 else e(v.start,v.hit-.08,u)*(1-e(0,.1,a))
		if gather>0 then
			for i=0,13 do
				local q=(i*.618+u*1.1)%1
				local an=i*2.4
				local r=(1-q)*620+60
				draw("Streak",800+cos(an)*r,y+sin(an)*r*.8,150*(1-q*.5),7,an,.7*sin(q*pi)*gather,if i%2==1 then ivory else accent:Lerp(white,.4))
			end
		end
		H.poster(L,b,fold,reduced)
		if not reduced and not close then element(draw,if v.spec then v.spec[2] else nil,accent,u,a,y,fold,false) end
		if not reduced and a>0 and a<.95 then
			for i=0,1 do
				local q=a-.09*i
				if q>0 then
					local r=300+1500*e(0,.8,q)
					draw("Shock",800,y,r,r,0,.85*(1-e(.06,.8,q)),if i==0 then col:Lerp(white,.6) else accent)
				end
			end
		end
		H.body(L,u,a,b,fold,reduced)
		if not reduced then
			-- A little light spills over the silhouette, so it reads as deep color and not flat black
			draw("Glow",800,y,1150,1080,0,.2*k*(1-lit),air[2])
			if not close then element(draw,if v.spec then v.spec[2] else nil,accent,u,a,y,fold,true) end
			for i=1,30 do
				local q=(i*.618+t*(.05+.03*(i%4)))%1
				local z=(if i%5==0 then 22 else 9)*(1+power)
				draw(if i%5==0 then "Star" else "Glow",800+L.hw*.97*sin(i*2.4+.2*sin(t+i)),450+L.hh*(1.13-2.18*q),z,z,0,sin(q*pi)^2*.8*k*(1-fold),if i%2==1 then ivory else accent:Lerp(white,.3))
			end
		end
		H.plate(L,b,fold,reduced)
		if reduced then return end
		if v.full and v.spec then
			for _,c in {.95,1.65} do
				local q=a-c
				if q>=0 and q<.16 then L.fill(paper,.55*(1-e(0,.16,q))) end
			end
			if close then
				local s=230*sin(pi*e(.98,1.6,a))
				draw("Star",860+30*e(.98,1.6,a),357,s,s,.2,.85,accent:Lerp(white,.75))
			end
		end
		-- The light folds into a card
		if fold>0 then
			local w=(.62-.43*fold)*900
			L.fill(rgb(8,8,30),.35*fold)
			draw("Glow",800,y+20,w*2.6,1200,0,.75*fold,col)
			draw("Column",800,y+20,w*1.15,840,0,fold,col:Lerp(white,.35))
			draw("Column",800,y+20,w*.72,820,0,fold,paper)
		end
		L.fill(paper,.62*e(0,.035,a)*(1-e(.05,.24,a)))
		L.fill(paper,if v==plan.shots[1] then 1-e(0,.34,u) else .5*(1-e(0,.16,u)))
	end
end
