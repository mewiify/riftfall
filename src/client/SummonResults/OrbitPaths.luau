local sin,cos,pi=math.sin,math.cos,math.pi
local function smooth(a,b,t)
	local x = math.clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end
local function mix(a,b,t) return a+(b-a)*t end
local function pulse(t,width) return math.exp(-(t/width)^2) end

return function(stars,lead,impact,turn,mythic)
	local rng = Random.new()
	local solo=#stars==1
	local side = if rng:NextNumber()<.5 then -1 else 1
	local angle = rng:NextNumber(-.09,.09)
	local orbitSeed = rng:NextNumber(0,2*pi)
	local rate = rng:NextNumber(4.15,4.63)
	local spin = if rng:NextNumber()<.5 then 1 else -1
	local function pull(at)
		return smooth(impact-(if mythic then .98 else .79),impact-.055,at)*(1-smooth(turn-.48,turn+.27,at))
	end
	local function launchTime(at)
		return smooth(.26,1.38,at)
	end
	local arrival=turn+1.17
	local tracks,trackSize={},nil
	local hz=36
	local frames=math.ceil((arrival+.42)*hz)
	local function bake(size)
		local w,h=size.X,size.Y
		local mobile=w/h<1.1
		local unit=math.min(w,h)
		-- Sample a moving 3D helix in camera space. Each binary shares its axis
		-- and the two photospheres remain half a revolution apart.
		local scale=if mobile then math.min(w/830,h/1490) else math.min(w/1600,h/900)
		local function flight(i,at)
			local k=i-1
			local lane=if solo then 0 elseif mobile then (k%5-2)/4 else (k-4.5)/9
			local row=if solo then 0 elseif mobile then math.floor(k/5)-.5 else 0
			local pair=if mobile then k%5 else math.floor(k/2)
			local slot=pair-2
			local first=if mobile then k<5 else k%2==0
			local sign=if first then -1 else 1
			local a=launchTime(at)
			local b=smooth(1.04,turn+.18,at)
			local c=smooth(turn,arrival,at)
			local centerX=.5+side*(-.035+.007*a+.061*b)
			local centerY=.437-.006*a+.097*b
			local fan=.189+.811*a
			local x,y,z
			if solo then
				local sweep=3.04*(at-.45)+.24*sin(3*at)
				x=centerX+side*fan*(.184*sin(sweep)-.048*cos(.54*sweep))
				y=centerY+fan*(.125*cos(sweep)+.045*sin(2*sweep))+.045*a
				z=.86*sin(sweep-.8)
			else
				-- Tip the orbital plane toward the camera. Widen the formation
				-- before landing so each reward arrives in its original slot.
				local finishAngle=if mobile then pi*.5 else 0
				-- Anchor the last turn to the card layout, easing angular speed
				-- continuously to zero without a snap or reversal at the handoff.
				local q=math.max(0,turn+.68-at)
				local travel=if q<.78 then q*q/1.56 else q-.39
				local phaseOffset=slot*1.1+1.24*sin(orbitSeed)+.24*sin(2.7*at+slot*.39)
				local theta=finishAngle-spin*(travel*(rate+.057*slot)+phaseOffset*smooth(0,2.22,q))
				local u=sign*cos(theta)
				local v=sign*sin(theta)
				z=sign*sin(theta+.54)+.12*cos(2.3*at+slot)
				local tilt=.48*cos(1.64*at+orbitSeed)+angle
				x=centerX+fan*(slot*.17+.057*u+.011*sin(2.1*at+slot*.78))
				y=centerY+fan*(slot*.074*tilt+.059*sin(2.23*at+slot*.97)
					+(if mobile then .108 else .137)*v-.013*slot*slot)
			end
			local lock=pull(at)
			if lock>0 then
				local event=at-impact
				local out=smooth(-.04,.45,event)
				if i==lead then
					x=mix(x,.5,lock)
					y=mix(y,.48,lock)
					z=mix(z,.45+out*.65,lock)
				else
					-- Keep the other nine pulls visible as the iris opens.
					local slotIndex=if i<lead then i-1 else i-2
					local slotAngle=if slotIndex%2==0 then pi+(slotIndex/2)*2*pi/9 else pi-((slotIndex+1)/2)*2*pi/9
					local theta=slotAngle+spin*(event*.75+.53*smooth(-.09,.57,event))
					local distance=.316+.044*out+.063*pulse(event-.21,.2)
					x=mix(x,.5+cos(theta)*distance*(if mobile then 1 else .84),lock)
					y=mix(y,.48+sin(theta)*distance*(if mobile then .65 else .93),lock)
					z=mix(z,-.26+.46*sin(theta+.54),lock)
				end
			end
			local targetX=w*.5+lane*(if mobile then 592 else 1332)*scale
			local targetY=h*.5+(if solo then (if mobile then -31 else 10) elseif mobile then row*495+5 else 17)*scale
			return mix(x*w,targetX,c),mix(y*h,targetY,c)-unit*.093*sin(pi*c),z*(1-c)
		end
		-- Bake one continuous path per pull. At a close passage bend the
		-- neighboring samples together, so a star banks around its partner.
		-- Trails and heads sample the same curves at every frame rate.
		if trackSize~=size then
			trackSize=size
			for i=1,#stars do
				local line=table.create(frames+1)
				for n=0,frames do
					local x,y,z=flight(i,n/hz)
					line[n+1]=Vector3.new(x,y,z)
				end
				tracks[i]=line
			end
			if not solo then
				for step=1,3 do
					for n=7,math.ceil((turn+.56)*hz) do
						local lock=pull((n-1)/hz)
						for i=1,9 do
							local path=tracks[i]
							for j=i+1,10 do
								local other=tracks[j]
								local delta=path[n]-other[n]
								local d2=delta.X^2+delta.Y^2
								local gap=unit*(.042+.046*launchTime((n-1)/hz)+(if i==lead or j==lead then lock*.093 else 0))
								if d2<gap*gap then
									local d=math.sqrt(d2)
									local dx,dy=delta.X,delta.Y
									if d<gap*.6 then
										-- Favor a sideways pass when paths approach head on.
										local dv=(path[n+1]-other[n+1])-(path[n-1]-other[n-1])
										local sign=if dy*dv.X-dx*dv.Y<0 then -1 else 1
										dx-=dv.Y*sign*.82
										dy+=dv.X*sign*.82
									end
									local move=Vector3.new(dx,dy,0)*(.56*(gap-d)/math.max(.01,math.sqrt(dx*dx+dy*dy)))
									for m=-5,5 do
										local bias=move*(.5+.5*cos(m*pi/6))
										path[n+m]+=bias
										other[n+m]-=bias
									end
								end
							end
						end
					end
				end
			end
		end
		local function orbit(i,at)
			local frame=math.max(0,at*hz)
			local n=math.floor(frame)
			local pos=tracks[i][n+1]:Lerp(tracks[i][n+2],frame-n)
			return pos.X,pos.Y,pos.Z
		end
		return orbit
	end
	local path
	return function(size)
		if size~=trackSize then path=bake(size) end
		return path
	end,pull
end