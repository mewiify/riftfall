const fs=require('fs')
let a=fs.readFileSync('animate.js','utf8')
.replace("act?pulse(0,4,4,6)","act?pulse(0,3,3,8)").replace("act?pulse(4,7,8,15)","act?pulse(3,8,8,16)").replace("1.2*float-4*wind+10*push","1.2*float-(act?2.5:4)*wind+6.5*push").replace("+4*wind-3*push","+(act?2:4)*wind-4.5*push").replace("-17*wind+26*push","-(act?11:17)*wind+24*push").replace("30*wind+14*push","(act?16:30)*wind+10*push").replace("if(wind>.75","if((cast&&wind>.75)").replace("if((act||cast)&&f>=4&&f<12)","if((act&&f>=2&&f<13)||(cast&&f>=4&&f<12))")
fs.writeFileSync('animate.js',a)
let player=fs.readFileSync('TrackerArt/init.luau','utf8')
.replace('if nextPose[1] ~= pose[1] then nextPose = pose end','-- Expressions only switch the atlas rectangle. Keep following the moving head.')
.replace('x=355,y=198','x=355,y=218')
.replace('local clip, elapsed, rate = "Idle", 0, 1','local clip, elapsed, rate = "Idle", 0, 1\n\tlocal previous, blendTime = {}, 0')
.replace('local alpha = frame - index',`local alpha = frame - index
		local weight = if blendTime > 0 then math.clamp(elapsed/blendTime,0,1) else 1
		weight = weight*weight*(3-2*weight)
		if weight >= 1 then blendTime = 0 end`)
.replace('view.Position = UDim2.fromScale(x / 1440, y / 1440)',`local angle = interpolate(pose[6], nextPose[6], alpha)
			local from = previous[i]
			if weight < 1 and from then
				x = interpolate(from[1],x,weight)
				y = interpolate(from[2],y,weight)
				angle = interpolate(from[3],angle,weight)
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)`)
.replace('view.Rotation = interpolate(pose[6], nextPose[6], alpha)','view.Rotation = angle')
.replace('clip = if seconds[name]',`-- Ease from the current breathing pose without resetting the neck on frame one.
		blendTime = if name == "Attack" or name == "Ability" then .095 else .045
		for i, view in views do
			previous[i] = {view.Position.X.Scale*1440, view.Position.Y.Scale*1440, view.Rotation}
		end
		clip = if seconds[name]`)
fs.writeFileSync('TrackerArt/init.luau',player)
