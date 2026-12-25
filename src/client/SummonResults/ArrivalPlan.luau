-- Pull records remain immutable. This list contains only indexes into the server order.
local UI=require(script.Parent.Parent.UIKit)
local heroes=require(game.ReplicatedStorage.Shared.Combat.HeroData)
local P={tiers={"Common","Rare","Epic","Legendary","Mythic"}}
local rgb=Color3.fromRGB
-- Move, effect, accent, eye X/Y in the 1440 rig, zoom, quiet beat.
P.cast={
	Pyre={"Flare","fire",rgb(255,104,38),718,534,2.18,"puff"},
	FrostKnight={"GlacierCut","frost",rgb(124,234,255),708,530,2.02,"snow"},
	Alchemist={"ToxicCloud","smoke",rgb(114,239,119),726,540,2.07,"bubble"},
	StormCaller={"Thunderclap","bolt",rgb(157,146,255),676,520,2.04,"static"},
	Warden={"Bulwark","shield",rgb(105,204,255),746,513,2.08,"salute"},
	Sniper={"LongShot","scope",rgb(255,194,90),730,555,2.09,"glint"},
	Acrobat={"RibbonDance","ribbon",rgb(246,103,158),724,555,2.07,"twirl"},
	Beekeeper={"Swarm","bees",rgb(255,191,50),730,595,2.24,"bee"},
	Tracker={"Ability","poison",rgb(167,235,83),767,548,2.15,"drop"},
	Guard={"Protect","shield",rgb(255,204,112),720,482,2.12,"bow"},
	Brawler={"Slam","stone",rgb(255,161,68),806,548,2.1,"flex"},
	Stoker={"Empowered","forge",rgb(255,145,54),764,540,2.1,"coal"},
	Skater={"Glide","trail",rgb(94,219,255),780,540,2.15,"spin"},
	Baker={"FreshBread","leaves",rgb(251,138,174),830,503,2.06,"bow"},
	Drummer={"Rally","rhythm",rgb(255,169,86),808,574,2.15,"tap"},
	Herbalist={"Regen","leaves",rgb(125,231,159),847,533,2.1,"sprout"},
}
function P.ease(a,b,t)
	local x=math.clamp((t-a)/(b-a),0,1)
	return x*x*(3-2*x)
end
function P.color(n)
	local c=UI.RARITY_COLORS[P.tiers[n]]
	return if n==1 then c:Lerp(Color3.new(1,1,1),.75) else c
end
function P.make(results,reduced)
	local all={}
	local lead=1
	for i,r in results do
		local hero=assert(heroes[r.id],r.id)
		local tier=r.rarity or hero.rarity
		local rank=assert(table.find(P.tiers,tier),tier)
		local v={i=i,id=r.id,name=hero.name,passive=hero.passive.id,tier=tier,rank=rank,
			fresh=r.new==true,spare=r.spare,color=P.color(rank),spec=P.cast[r.id]}
		all[i]=v
		if rank>all[lead].rank or (rank==all[lead].rank and v.fresh and not all[lead].fresh) then lead=i end

	end
	-- Every hero gets a reveal, best first: rarity, then new heroes before copies (Earl, 2026-12-17).
	local shots=table.clone(all)
	table.sort(shots,function(a,b)
		if a.rank~=b.rank then return a.rank>b.rank end
		if a.fresh~=b.fresh then return a.fresh end
		return a.i<b.i
	end)
	local gate=if reduced then .54 else 4.6
	local length=gate
	for n,v in shots do
		v.n=n
		v.at=length
		v.full=v.rank>=4 and v.fresh
		v.myth=v.full and v.rank==5
		v.quick=v.rank<=2
		v.duration=if reduced then 1.46 elseif v.myth then 6.5 elseif v.full then 5 elseif v.quick then 1.6 else 2.6
		v.hit=if reduced then .28 elseif v.myth then 3 elseif v.full then 1.5 elseif v.quick then .39 else .78
		v.title=if reduced then .45 elseif v.full then v.hit+1.65 elseif v.quick then .77 else 1.56
		v.start=if reduced then 0 elseif v.full then .35 elseif v.quick then .07 else .14
		if v.id=="Riftwalker" and not reduced then
			-- His own cutscene: the card is sewn and torn, he is lit at 5.2 s, and his name comes once he stands still.
			v.duration,v.hit,v.title,v.start=10.6,5.18,6.8,.35
		end
		length+=v.duration
	end
	return {all=all,shots=shots,lead=all[lead],reduced=reduced,gate=gate,length=length}
end
return P
