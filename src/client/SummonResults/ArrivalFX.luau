-- One signature element for each kind of hero, drawn behind and in front of them.
-- Kinds come from ArrivalPlan.cast. The hero's own move still comes from their original clip.
local P=require(script.Parent.ArrivalPlan)
local e=P.ease
local sin,cos,pi=math.sin,math.cos,math.pi
local white=Color3.new(1,1,1)
local amber,teal=Color3.fromRGB(255,206,120),Color3.fromRGB(96,210,190)
local FAMILY={fire="fire",forge="fire",smoke="mist",poison="mist",shield="ward",frost="shards",stone="shards",
	bolt="bolt",scope="streak",trail="streak",ribbon="ribbon",rhythm="ribbon",leaves="drift",bees="drift"}
return function(draw,kind,tint,u,a,y,fold,front)
	if a<=0 or fold>=1 then return end
	local family=FAMILY[kind] or "crest"
	local peak=e(.02,.14,a)*(1-e(.7,1.5,a))
	local calm=e(.4,1.2,a)*(1-fold)*.55
	local pale=tint:Lerp(white,.4)
	local count=if front then 10 else 16
	local function arcs(n,size,speed)
		for i=0,n-1 do
			local r=(size+170*i)*(.7+.4*e(0,.5,a))*1.25
			draw("Arc",800,y,r,r,-a*(speed-i*.6)-i*2.1,peak*.95,if i==0 then pale else tint)
		end
	end
	local function burst(spread,tall,alpha)
		for i=0,count-1 do
			local an=i*2.4
			local r=300+190*((i*.618)%1)+spread*e(0,1,a)
			local z=20+13*(i%3)
			draw(if tall then "Shard0" else "Shard1",800+cos(an)*r*1.25,y+sin(an)*r*.85,z,z*(if tall then 1.83 else 1),
				an+1.57+a*.4,(peak+calm*.6)*alpha,tint:Lerp(white,.25+.2*(i%2)))
		end
	end
	if family=="fire" then
		if not front then
			for i=0,2 do
				local r=(640+170*i)*(.7+.4*e(0,.5,a))*1.25
				draw("Arc",800,y,r,r,-a*(3.2-i*.6)-i*2.1,peak*.95,if i==0 then amber else tint)
			end
		end
		for i=0,count-1 do
			local q=(i*.618+a*(.62+.2*(i%3))+(if front then .3 else 0))%1
			local side=if i%2==1 then 1 else -1
			local x=800+side*(if front then 330 else 210+250*((i*.39)%1))+side*70*q*(1+i%3)+18*sin(u*5+i)
			local z=(if front then 26 else 40)*(1.2-q)*(.7+.5*((i*.7)%1))
			draw("Ember",x,y+330-620*q,z,z*1.7,.22*sin(u*4+i),sin(q*pi)*(peak+calm),if i%3==0 then amber else tint)
		end
	elseif family=="mist" then
		for i=0,(if front then 5 else 11) do
			local q=(i*.37+a*.16)%1
			local side=if i%2==1 then 1 else -1
			local z=(260+260*q)*(if front then .7 else 1)
			draw("Glow",800+side*(150+330*((i*.618)%1)+90*q)+20*sin(u*1.3+i),y+330-300*q-(i%3)*30,z*1.35,z*.9,0,
				sin(q*pi)*(peak*.55+calm*.5)*(if front then .45 else 1),if i%4==3 then teal else tint:Lerp(white,.12*(i%3)))
		end
		if not front then
			local r=1150*(.75+.25*e(0,.6,a))
			draw("Swirl",800,y+40,r,r,-a*.7,.42*peak+.12*calm,tint)
		end
		for i=0,count-1 do
			local q=(i*.618+a*.45)%1
			local z=18+29*((i*.7)%1)
			draw("Glow",800+(if i%2==1 then 1 else -1)*(190+340*((i*.41)%1)),y+320-560*q,z,z,0,sin(q*pi)*(peak+calm),pale)
		end
	elseif family=="ward" then
		if not front then
			local r=880*(.82+.18*e(0,.22,a))*(1+.03*sin(a*6)*peak)
			draw("Seal",800,y,r,r,-.5*a,peak*.95,pale)
			draw("Shock",800,y,r*1.1,r*1.1,0,peak*.9,pale)
		end
		burst(90,true,1)
	elseif family=="shards" then
		burst(190,kind=="frost",1)
		if not front and kind=="frost" then draw("Glow",800,y+300,1300,420,0,.5*peak+.25*calm,tint) end
	elseif family=="bolt" then
		local flash=(if sin(a*61)>-.25 then 1 else .35)*e(0,.03,a)*(1-e(.35,.8,a))
		if not front then
			for _,b in {{430,.16,330},{1180,-.2,330},{805,0,420}} do
				draw("TearGlow",b[1],y-30,b[3]*1.5,900,b[2],flash,tint)
				draw("Tear",b[1],y-30,b[3],900,b[2],flash)
			end
		end
		for i=0,count-1 do
			local an=i*2.4
			local r=260+300*e(0,.7,a)*(.5+(i*.618)%1)
			draw("Streak",800+cos(an)*r*1.2,y+sin(an)*r*.9,90+50*(i%3),9,an,peak,pale)
		end
	elseif family=="streak" then
		local slope=if kind=="scope" then -.2 else -.06
		for i=0,(if front then 1 else 5) do
			local travel=e(0,.55+.05*i,a)
			local off=(i-2.5)*(if front then 210 else 92)
			draw("Streak",800+(-520+1040*travel)*(if i%2==0 then 1 else -1),y+off+(if kind=="trail" then 150 else 0),1500*(1-.3*(i%3)),if i%3==0 then 26 else 12,slope,
				peak*(if front then .5 else .95),if i%2==0 then tint else pale)
		end
	elseif family=="ribbon" then
		if not front then arcs(3,600,if kind=="rhythm" then 1.4 else 3.4) end
		if kind=="rhythm" and not front then
			for i=0,2 do
				local q=(a-.2*i)/.6
				if q>0 and q<1 then draw("Shock",800,y,420+760*q,420+760*q,0,.7*(1-q),if i%2==0 then tint else pale) end
			end
		end
	elseif family=="drift" then
		for i=0,count-1 do
			local q=(i*.618+a*(.28+.08*(i%3)))%1
			local an=i*2.4+a*(if kind=="bees" then 2.2 else .8)
			local r=250+230*q
			local z=if kind=="bees" then 15 else 30
			draw(if kind=="bees" then "Glow" else "Ember",800+cos(an)*r*1.2,y+sin(an)*r*.8+(if kind=="bees" then 14*sin(u*9+i) else 60*q),z,z*(if kind=="bees" then 1 else 1.6),an,sin(q*pi)*(peak+calm),if i%3==0 then pale else tint)
		end
		if not front then arcs(2,640,1.8) end
	elseif not front then
		arcs(2,640,2.4)
	end
end
