const fs=require('fs')
const read=f=>fs.readFileSync(f,'utf8').replaceAll('\r','')
let s=read('original/TrackerArt/init.luau')
s=s.replace('decode("Icons", 512)','decode("Icons", 256)').replace('if not ok then warn','if not ok then\n\tfor _, object in textures do object:Destroy() end\n\ttable.clear(textures)\n\twarn')
.replace('head, hood and capelet','hair, glasses and collar').replace('337,y=196,size=693','478,y=206,size=579').replace(/local PORTRAIT_LAYERS = .*/,'local PORTRAIT_LAYERS = {Back=true, Head=true, Hair=true, Costume=true, Far=true}')
.replace('2 splash, 3 projectile, 7 Mark','2 Poison, 3 projectile, 7 splash').replace('image(parent, icons, 256','image(parent, icons, 128').replaceAll('* 256','* 128').replace('Vector2.new(0,256)','Vector2.new(0,0)')
.replace('function Art.actor',`local anchors = {
	Far={267/333,122/458,51/218,53/327},
	Lift={267/333,122/458,45/354,93/248},
	CastArm={267/333,122/458,56/414,77/168},
	Palm={65/333,117/458,334/384,65/226},
	Throw={65/333,117/458,360/414,77/168},
}
local function offset(w,h,angle,u,v)
	local dx,dy = (u-.5)*w,(v-.5)*h
	local c,s = math.cos(math.rad(angle)),math.sin(math.rad(angle))
	return c*dx-s*dy, s*dx+c*dy
end

function Art.actor`)
.replace('local frames = motion[clip]','local torso, orb = nil, nil\n\t\tlocal frames = motion[clip]')
.replace('view.Name == "Arm-cast"','anchors[pose[1]]').replace('view.Name ~= "Arm-cast"','not anchors[pose[1]]')
.replace('local angle = interpolate(pose[6], nextPose[6], alpha)','local angle = pose[6] + ((nextPose[6]-pose[6]+180)%360-180)*alpha')
.replace('angle = interpolate(from[3],angle,weight)','angle = from[3]+((angle-from[3]+180)%360-180)*weight')
.replace('view.Position = UDim2.fromScale(x / 1440, y / 1440)',`-- Keep both shoulders on the lapels through hand swaps and interruptions.
			if view.Name == "Costume" then torso = view end
			if view.Name == "Orb" then orb = view end
			local mount = anchors[pose[1]]
			if mount and torso then
				local sx,sy = offset(torso.Size.X.Scale*1440,torso.Size.Y.Scale*1440,torso.Rotation,mount[1],mount[2])
				local dx,dy = offset(width,height,angle,mount[3],mount[4])
				x,y = torso.Position.X.Scale*1440+sx-dx,torso.Position.Y.Scale*1440+sy-dy
			end
			if view.Name == "Palm" and orb then
				if pose[1] == "Palm" then
					local px,py = offset(width,height,angle,89/384,95/226)
					local ox,oy = offset(orb.Size.X.Scale*1440,orb.Size.Y.Scale*1440,orb.Rotation,145/275,275/389)
					orb.Position = UDim2.fromScale((x+px-ox)/1440,(y+py-oy)/1440)
				else
					orb.Visible = false
				end
			end
			view.Visible = width > .5 and height > .5
			view.Position = UDim2.fromScale(x / 1440, y / 1440)`)
.replace(/local arm = src:FindFirstChild[\s\S]*?local start = if volley/,`local sweep = src:FindFirstChild("Sweep",true)
		local arm = src:FindFirstChild("Far",true)
		local hand = center(src) + Vector2.new(src.AbsoluteSize.X*.30,0)
		if not volley and sweep and sweep.Visible then
			hand = center(sweep) + sweep.AbsoluteSize*Vector2.new(.35,.18)
		elseif arm then
			hand = center(arm) + arm.AbsoluteSize*Vector2.new(.35,-.2)
		end
		local start = if volley`)
.replace('if volley then 22 else 0','if volley then 63 else 0')
fs.writeFileSync('TrackerArt/init.luau',s)
const ui=read('original/PyreShowcase.luau')
if(!ui.includes('DART FROG'))throw Error('showcase changed')
fs.writeFileSync('PyreShowcase.luau',ui.replace('DART FROG','BACK ROW').replace('btn(left,.065,.835,.41,.125,"Attack"','btn(left,.065,.835,.41,.125,if scout then "Poison sweep" else "Attack"'))

