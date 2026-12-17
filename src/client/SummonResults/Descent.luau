-- Independent descending paths in the tracking camera's frustum.
-- A pair crosses twice, with one body leading its partner in both height and depth.
local sin,cos,pi=math.sin,math.cos,math.pi
local function ease(a,b,t)
	local x=math.clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end
return function(stars,rng,impact,finish)
	local side=if rng:NextNumber()<.5 then -1 else 1
	local phase=rng:NextNumber(0,2*pi)
	local pairs={}
	for k=1,5 do
		pairs[k]={phase=rng:NextNumber(-.41,.41),first=rng:NextNumber(.59,1.12),second=rng:NextNumber(2.56,3.13),
			sign=if rng:NextNumber()<.5 then 1 else -1}
	end
	local solo=#stars==1
	for i,s in stars do
		local k=math.floor((i+1)/2)
		local lead=(if i%2==1 then 1 else -1)*pairs[k].sign
		s.start=if s.red then impact-.10 else 1.30+.16*(s.weight-1)*9-.27*lead+.15*sin(k*2.2+phase)
		s.duration=if s.red then .15 else rng:NextNumber(.76,1.04)
	end
	local function point(i,t)
		local u=math.clamp(t/finish,0,1)
		local fall=.66*u+.34*u*u
		if solo then
			return .5+side*(.314-.63*u+.076*sin(2*pi*u)),.073+.839*fall,59-34*u
		end
		local k=math.floor((i+1)/2)
		local p=pairs[k]
		local s=if i%2==1 then -1 else 1
		local lead=-p.sign*s
		local a=ease(p.first-.36,p.first+.89,t)
		local b=ease(p.second-.41,p.second+1.03,t)
		local pass=a-b
		local arc=phase+.97*k+p.phase+u*4.4
		local center=.5+(k-3)*(.173+.008*sin(pi*u))
		local drift=side*(.041-.082*u)+.008*sin(arc)
		local x=center+drift+s*.046*(1-2*pass)
		local spread=.054+.052*sin(pi*u*.81)+.025*sin(arc+.75)
		local y=.137+.622*fall+(.035+.04*math.sin(pi*u))*sin(phase+k*2.5+1.45*u)+lead*spread
		local depth=60-32*u-6*lead+5*cos(arc)+s*4*sin(pi*pass)
		return math.clamp(x,.052,.948),math.clamp(y,.038,.947),depth
	end
	return point,side
end