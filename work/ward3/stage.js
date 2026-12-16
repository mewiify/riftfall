const fs=require('fs')
let s=fs.readFileSync('original/WardenArt/init.luau','utf8').replace('390,y=176,size=666','487,y=178,size=545')
s=s.replace('function Art.actor',`-- Convert a grip in local texture coordinates to a rotated offset in the stage.
local function offset(w,h,angle,u,v)
	local dx,dy=(u-.5)*w,(v-.5)*h
	local a=math.rad(angle)
	return dx*math.cos(a)-dy*math.sin(a), dx*math.sin(a)+dy*math.cos(a)
end

function Art.actor`).replace('local frames = motion[clip]','local arm = nil\n\t\tlocal frames = motion[clip]').replace('view.Position = UDim2.fromScale(x / 1440, y / 1440)',`-- Keep the kite shield on the fist through interpolation and interrupted actions.
			if view.Name == "Arm-shield" then arm = view end
			if view.Name == "Shield" and arm then
				local gx,gy = offset(arm.Size.X.Scale*1440,arm.Size.Y.Scale*1440,arm.Rotation,247/315,400/474)
				local sx,sy = offset(width,height,angle,309/457,402/898)
				x,y = arm.Position.X.Scale*1440+gx-sx, arm.Position.Y.Scale*1440+gy-sy
			end
			view.Position = UDim2.fromScale(x / 1440, y / 1440)`).replace('size = part.AbsoluteSize.Y*1.32','size = part.AbsoluteSize.Y*1.12').replace('v.ZIndex=14','v.ZIndex=14\n\t\tif badge==2 then v.ImageTransparency=.36 end')
fs.writeFileSync('WardenArt/init.luau',s)

