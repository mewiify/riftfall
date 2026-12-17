-- The gate: a star falls, three bearings wake, the rarity climbs, everything draws in, the gate cracks.
local P=require(script.Parent.ArrivalPlan)
local e=P.ease
local rgb=Color3.fromRGB
local sin,cos,pi,exp=math.sin,math.cos,math.pi,math.exp
local TAU=pi*2
local white,ivory=Color3.new(1,1,1),rgb(255,242,202)
local ice,gold,night=rgb(149,224,255),rgb(255,214,130),rgb(84,94,146)
local paper=rgb(255,250,239)
return function(gui,plan,own,L)
	local function keep(o,k,v)
		local old=o[k]
		own(function() o[k]=old end)
		o[k]=v
	end
	for _,g in gui.Parent:GetChildren() do
		if g:IsA("ScreenGui") and g~=gui and g.Enabled and (g.Name:match("^Riftfall") or g.Name=="TutorialGui") then
			keep(g,"Enabled",false)
		end
	end
	local draw=L.draw
	return function(t)
		local reduced=plan.reduced
		local fade=if reduced then 1-e(0,.25,t) else 1-e(0,.6,t)
		if reduced then t=2.95 end
		local inhale=e(3.28,3.75,t)
		local rush=math.max(0,t-4.09)
		local open=t>=4
		local hit=math.max(0,t-4)
		local dive=e(0,.53,rush)^2
		local charge=e(.8,2.14,t)
		local push=e(0,3.55,t)
		local step=math.clamp(1+math.floor((t-2.2+.00001)/.16),1,plan.lead.rank)
		local warm=t<2.2
		local col=if warm then ice else P.color(step)
		local trim=if warm then gold else col
		local age=if warm then 9 elseif reduced then 9 else t-2.2-(step-1)*.16
		local bump=exp(-age*7)
		local shake=if open then 7*exp(-hit*7) else 0
		local sx,sy=shake*sin(t*91),shake*cos(t*77)
		local x,y=800+sx,450+sy+(1-push)*8
		local Z=(1+.14*push-.035*inhale+(if open then .05*e(0,.1,hit) else 0))*(1+6*dive)
		local u=14.6*Z
		local bright=col:Lerp(white,.35)

		L.sky(1.08+.05*push+.75*dive,(1-push)*-26+sx*.5,(1-push)*-22+sy*.5-12)
		for i=1,46 do
			local q=(i*.618+t*(.018+.012*(i%4)))%1
			local d=1-.9*inhale+1.2*e(0,.5,rush)
			local s=(if i%7==0 then 15 else 7)*(1+.3*sin(t*2+i))
			draw(if i%7==0 then "Star" else "Glow",800+L.hw*.95*sin(i*4.08)*d,450+L.hh*(1-2*q)*d,s,s,0,sin(q*pi)^2*.75,if i%2==0 then ice else ivory)
		end
		-- Colored air behind the gate
		draw("Glow",x,y,1500*Z,1250*Z,0,.2+.3*charge,if warm then rgb(70,120,235) else col:Lerp(rgb(70,90,220),.25))
		draw("Rays",x,y,1650*Z,1650*Z,t*.05,.34*charge*(1-inhale*.4)+(if open then .5 else 0),bright)
		draw("Rays",x,y,1350*Z,1350*Z,-t*.07+2,.14*charge,ivory)
		-- The rift itself
		local th=u*(19+13*charge)*(1-.42*inhale)
		draw("Glow",x,y,80*u,80*u,0,.16*e(.8,1.1,t),trim)
		draw("Void",x,y,th*1.75,th*1.75,0,1)
		draw("Swirl",x,y,th*1.62,th*1.62,-t*.55-charge,.36+.42*charge,col:Lerp(rgb(70,90,240),.42))
		draw("Swirl",x,y,th*1.24,th*1.24,-t*.95+2,.2+.3*charge,col:Lerp(white,.5))
		draw("Void",x,y,th*.92,th*.92,0,.8)
		draw("Seal",x,y,u*27,u*27,t*.12,.2*charge*(1-inhale),col)

		-- Three bearings wake one at a time and line up during the inhale
		local function turn(i)
			local q=t-.8-.44*(i-1)
			return -.083*e(-.13,0,q)+.52*e(0,.35,q)-.085*e(.35,.54,q)+math.max(0,q)^1.4*(.13+.12*i)*(if i==1 then .35 else .6)
		end
		local function wake(i)
			local q=t-.8-.44*(i-1)
			return e(-.06,.16,q),if q<0 then 0 else exp(-q*3.6),q
		end
		local seen=e(.02,.55,t)
		local litColor=trim:Lerp(white,.25)
		local function part(id,lit,px,py,w,h,r,on,pop)
			draw(id,px,py,w,h,r,seen*(1-on),night)
			draw(id,px,py,w,h,r,on)
			draw(lit,px,py,w,h,r,on*(.62+.38*pop),litColor)
			draw(lit,px,py,w,h,r,on*pop*.8)
		end
		local function halo(r,q)
			if q>0 and q<.9 and not reduced then
				local s=2.33*r*(1+.5*e(0,.9,q))
				draw("Shock",x,y,s,s,0,.6*(1-e(.05,.9,q)),trim)
			end
		end
		local on1,pop1,q1=wake(1)
		local on2,pop2,q2=wake(2)
		local on3,pop3,q3=wake(3)
		local R=26*u
		local a1=turn(1)
		local size=R/620*1400*(1+.012*pop1)
		part("Outer","OuterLit",x,y,size,size,a1,on1,pop1)
		for i=0,7 do
			local a=a1+i*TAU/8+TAU/16
			local long=i%2==1
			local ext=R+u*(if long then 2.6 else 1.8)+u*(1.1*charge+2.2*inhale+(if open then 2.5 else 0))
			local nh=u*18*(if long then 1 else .74)
			-- The gem sits a little below the picture's center
			local lift=ext-nh*.113
			part("Needle","NeedleLit",x+sin(a)*lift,y-cos(a)*lift,nh*240/620,nh,a,on1,pop1)
		end
		local t2=turn(2)
		local tilt=.34+.3*(.5+.5*cos(t2*1.3))
		local e2=21.2*u/510*1100
		local phi=-.52-t2*.42
		part("Ecl","EclLit",x,y,e2,e2*math.lerp(tilt,1,inhale),phi,on2,pop2)
		part("Ecl","EclLit",x,y,e2,e2*math.lerp(tilt*.82,1,inhale),-phi*.9+.35,on2,pop2)
		local i3=15.2*u/400*1100*(1-.1*inhale)*(1+.02*pop3)
		part("Inner","InnerLit",x,y,i3,i3,-turn(3),on3,pop3)
		halo(R,q1)
		halo(21.2*u,q2)
		halo(15.2*u,q3)
		-- Ribbons of light pulled inward
		local ribbon=e(1.2,2.2,t)*(1-e(3.6,3.76,t))
		for i=0,3 do
			local far=i%2==1
			local r=u*(if far then 19.5 else 11.8)*(1-.72*inhale)*(1+.04*sin(t*2+i))*2.33
			draw("Arc",x,y,r,r,-(t*(if far then 1.15 else 1.7)+i*TAU/4+inhale*2.4),ribbon*(if far then .5 else .62),if far then ivory else col)
		end
		-- The falling key
		if t<1 then
			for i=9,0,-1 do
				local k=e(0,.8,t-i*.022)
				local s=if i>0 then 90-i*7 else 230
				draw(if i>0 then "Glow" else "Star",x+u*2*sin(k*pi),y-u*30*(1-k)*(1-.1*k),s,s,0,
					(if i>0 then .3*(1-i/10) else 1)*(1-e(.84,.98,t)),if i>0 then ice else ice:Lerp(white,.6))
			end
		end
		if t>.74 and t<1.5 then
			local s=u*38*e(.74,.84,t)
			draw("Star",x,y,s,s,0,1-e(.86,1.45,t),ice:Lerp(white,.5))
		end
		-- One light for each pull, in the server's order
		if t<3.78 then
			local count=#plan.all
			for n,result in plan.all do
				local i=n-1
				local lead=result.i==plan.lead.i
				local function at(q)
					local rise=e(.83+i*.049,1.87+i*.03,q)
					local focus=if lead then e(1.74,2.2,q) else 0
					local a=TAU*i/count+q*.79+rise*.86
					local o=(1-focus)*(1-e(3.28,3.75,q))
					return x+u*13.6*cos(a)*o,y-u*(-19*(1-rise)+9.2*sin(a)*rise)*o,rise,focus
				end
				local bx,by,rise,focus=at(t)
				if rise<=0 then continue end
				local c=if lead then col elseif warm then ice else result.color
				for j=6,1,-1 do
					local tx,ty=at(t-j*.046)
					local s=u*(3.2-j*.34)*(1+focus)
					draw("Glow",tx,ty,s,s,0,.34*(1-j/7)*rise*(1-focus),c)
				end
				local r=u*(.72+1.1*focus)*(1-inhale*.5)*rise*(if lead then 1+.55*bump else 1)
				draw("Glow",bx,by,r*10,r*10,0,.8*rise,c)
				draw("Glow",bx,by,r*3.4,r*3.4,0,.95*rise,c:Lerp(white,.72))
				local s=r*(if lead then 15 else 8.5)
				draw("Star",bx,by,s,s,0,rise,c:Lerp(white,.68))
			end
		end
		-- One clean pulse for every step up in rarity
		if age<.7 then
			local s=u*(9+34*e(0,.7,age))
			draw("Shock",x,y,s,s,0,.85*(1-e(.05,.7,age)),col:Lerp(white,.3))
		end
		-- The held breath
		if inhale>0 then
			for i=0,21 do
				local a=i*2.4+.3
				local q=(i*.71)%1
				local r=(.2+.62*q)*(1-.97*e(3.2+.14*q,3.76,t))*900
				draw("Streak",x+cos(a)*r,y+sin(a)*r,(90+260*e(3.27,3.66,t))*(.6+q*.6),9,a,.75*e(3.16,3.42,t)*(1-e(3.68,3.78,t)),if i%2==0 then col else ivory)
			end
			if not open then L.fill(rgb(5,6,24),.74*inhale) end
			local s=u*(5+.48*sin(t*30))*(1+5*e(3.93,4,t))
			draw("Glow",x,y,s*3.4,s*3.4,0,.8*inhale*(1-e(4,4.1,t)),col)
			draw("Star",x,y,s*3.6,s*3.6,0,inhale*(1-e(4,4.12,t)),col:Lerp(white,.7))
		end
		if open then
			local tall=1160*math.lerp(.25,1,e(0,.06,hit))*(1+.9*dive)
			local wide=tall*.5*(.42+.45*e(0,.1,hit)+1.5*e(.06,.4,rush))
			local bloom=e(.04,.3,rush)
			tall*=math.max(1,L.hh/450)
			draw("Glow",x,y,900+wide,1100*Z^.3,0,.62,col)
			draw("TearGlow",x,y,wide*1.7,tall*1.04,.05,1,col:Lerp(white,.12))
			draw("Tear",x,y,wide*1.5,tall*1.02,.05,1,col:Lerp(white,.55))
			draw("Tear",x,y,wide,tall,.05,1)
			draw("Glow",x,y,900+3600*bloom,1500+2200*bloom,0,bloom,paper)
			for i=0,1 do
				local q=hit-i*.07
				if q>0 then
					local s=220+2300*e(0,.5,q)
					draw("Shock",x,y,s,s,0,.9*(1-e(.08,.5,q)),if i==0 then white else col)
				end
			end
			for i=0,17 do
				local a=i*2.4+.5
				local r=u/Z*(4+i%7*1.6+64*hit^1.15*(1+.5*(i%3)))
				local s=(20+9*(i%5))*(1+3.4*hit)
				local long=i%2==1
				draw(if long then "Shard0" else "Shard1",x+cos(a)*r,y+sin(a)*r,s,s*(if long then 1.83 else 1),
					a*2+hit*(if long then 5 else -4),1-e(.42,.6,hit),if i%3==0 then ivory else col:Lerp(white,.25))
			end
			L.fill(paper,.55*(1-e(.02,.16,hit))+e(.12,.36,rush))
		end
		L.fill(rgb(4,5,20),fade)
	end
end
