-- Small preallocated accents orbit OUTSIDE the face. The actual drawings,
-- including projectiles and expression swaps, come from the original clips.
local P=require(script.Parent.ArrivalPlan)
local e=P.ease
local px=UDim2.fromOffset
local sin,cos,pi=math.sin,math.cos,math.pi
local ivory=Color3.fromRGB(255,237,184)
return function(root,box,glow,circle)
	local petals={}
	for i=1,24 do
		local petal=box(root,"Shard",if i%5==0 then 7 else 4)
		local shape=Instance.new("UICorner",petal)
		local light=glow(root,"Afterglow",4)
		local stripe=box(petal,"Inlay",1)
		stripe.Size=UDim2.fromScale(.76,.46)
		stripe.BackgroundColor3=ivory
		local grad=Instance.new("UIGradient",petal)
		grad.Rotation=90
		grad.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.62,0),NumberSequenceKeypoint.new(1,.1)})
		petals[i]={petal,shape,light,stripe}
	end
	local disk=glow(root,"Landing",5)
	local bolt=glow(root,"Beam",7)
	local aura=glow(root,"Magic",5)
	local sparks={}
	for i=1,6 do
		local p=box(root,"Release",7)
		local rim=Instance.new("UICorner",p)
		sparks[i]={p,rim}
	end
	local note=glow(root,"Echo",7)
	return function(w,h,s,v,u,a,fold,reduced)
		local spec=v and v.spec
		local kind=if spec then spec[2] else "crest"
		local tint=if spec then spec[3] elseif v then v.color else ivory
		local hit=if reduced or not v then 0 else e(.02,.16,a)*(1-e(.38,.83,a))
		local pulse=if kind=="rhythm" then .74+.26*cos(33*a) else 1
		local beat=if reduced or not v then 0 else sin(pi*e(.62,1.43,u-v.title))
		local lift=e(.09,.85,a)
		local pre=if v and not reduced then e(v.start,v.hit-.08,u)*(1-e(0,.12,a)) else 0
		local accent=if kind=="bees" or kind=="bolt" or kind=="scope" then pre else 0
		local energy=math.max(hit,accent*.72)
		local strength=if v then .5+.135*v.rank else 0
		local scale=s*strength
		aura.Visible=energy>0
		aura.ImageColor3=tint
		aura.ImageTransparency=1-energy*.83
		aura.Position=px(w/2,h*.58)
		aura.Size=px(scale*(1.2+lift),scale*.97)
		disk.Visible=hit>0
		disk.Position=px(w/2,h*.872)
		disk.Size=px(scale*(.42+lift*1.23),scale*(.046+lift*.14))
		disk.ImageColor3=tint
		disk.ImageTransparency=1-hit*.84*pulse
		bolt.Visible=kind=="scope" or kind=="trail" or kind=="shield"
		bolt.Position=px(w*.5,h*(if kind=="scope" then .43 else .79))
		bolt.Rotation=if kind=="scope" then -12 else 0
		bolt.Size=px(w*1.5,s*(if kind=="shield" then .27 else .071))
		bolt.ImageTransparency=1-energy*.87
		bolt.ImageColor3=tint
		note.Visible=beat>0
		note.Position=px(w*.5+s*(.225+.035*beat),h*.396-.11*s*beat)
		note.Size=px(.23*s*beat,.23*s*beat)
		note.ImageTransparency=1-.77*beat
		note.ImageColor3=tint
		for i,q in sparks do
			local p=q[1]
			p.Visible=beat>.001 and spec~=nil
			if not p.Visible then continue end
			local sig=spec[7]
			local liftBeat=e(.62,1.43,u-v.title)
			local a=i*2.4+liftBeat*2
			local fall=sig=="snow" or sig=="drop"
			local side=if sig=="bee" or sig=="twirl" then cos(a) else .81+.18*sin(a)
			local spread=if sig=="tap" or sig=="flex" or sig=="salute" then .13 else .062
			local x=w/2+s*(side*.29+spread*cos(a))
			local y=h*.39+s*(spread*sin(a)+(if fall then .13 else -.17)*liftBeat)
			local r=s*(.003+.009*beat)
			p.Size=px(r,r*(if sig=="static" or sig=="glint" then 3.3 else 1.5))
			p.Position=px(x,y)
			p.Rotation=math.deg(a)
			q[2].CornerRadius=UDim.new(if fall or sig=="bubble" then .5 else .08,0)
			p.BackgroundColor3=if i%2==0 then tint else ivory
			p.BackgroundTransparency=1-beat
		end
		for i,set in petals do
			local p,shape,light,stripe=table.unpack(set)
			local fire=kind=="fire" or kind=="forge"
			local mist=kind=="smoke" or kind=="poison"
			local flat=kind=="trail" or kind=="stone"
			local r=.32+.063*sin(i*73)+lift*(.11+.22*(i%5)/5)
			local angle=i*2.4+.29*lift+.12*u
			local x,y=cos(angle)*r,sin(angle)*r
			if fire or mist or kind=="leaves" then
				x=(if x<0 then -1 else 1)*(.22+.32*((i*.618)%1)+.05*sin(6*u+i))
				y=.42-.33*((i*.39)%1)-lift*(.3+.56*(i%5)/5)
			elseif flat then y=.35+.072*sin(i*4) x*=1.39 end
			local thick=if kind=="bees" then .012 elseif kind=="bolt" then .004 else .009+.02*(i%4)/4
			local length=if mist or kind=="bees" then thick*1.3 elseif fire then thick*3 else thick*(2+i%4)
			if kind=="ribbon" or kind=="rhythm" then length=.111 end
			local size=scale*(.67+.33*energy)*pulse
			local pos=px(w/2+x*s,h*.465+y*s)
			local angleDeg=if fire or mist then -18+26*sin(i+u*4) else math.deg(angle)+90
			if kind=="ribbon" then angleDeg-=90 end
			local color=if i%4==0 and not fire then ivory else tint
			p.Visible=energy>0 and i<=9+math.floor(strength*12)
			light.Visible=p.Visible
			if not p.Visible then continue end
			p.Position=pos
			p.Rotation=angleDeg
			shape.CornerRadius=UDim.new(if fire or mist or kind=="leaves" then .5 else .04,0)
			p.Size=px(size*thick,size*length)
			p.BackgroundTransparency=1-energy*(if mist then .42 else .95)
			p.BackgroundColor3=color
			stripe.BackgroundTransparency=1-energy*.9
			light.Position=pos
			light.Rotation=angleDeg
			light.ImageColor3=color
			light.Size=px(size*thick*(if mist then 12 else 5),size*length*2.6)
			light.ImageTransparency=1-energy*.68
		end
	end
end
