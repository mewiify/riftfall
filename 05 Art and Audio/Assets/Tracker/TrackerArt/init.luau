-- Client-side Tracker textures shared by the battle and collection screens.
local Art = {}
local assets = game:GetService("AssetService")
local encoding = game:GetService("EncodingService")
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local index = require(script:WaitForChild("Index"))
local textures = {}
local function decode(key, edge)
	local pieces = {}
	for i = 1, index[key] do
		pieces[i] = require(script:WaitForChild(key .. i))
	end
	local packed = encoding:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == edge * edge * 4, "Invalid Tracker atlas length")
	local size = Vector2.new(edge, edge)
	local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
	image:WritePixelsBuffer(Vector2.zero, size, rgba)
	textures[key] = image
	return Content.fromObject(image)
end
local ok, atlas = pcall(decode, 'Parts', 1024)
Art.ready = ok
if not ok then warn('Tracker art unavailable', atlas) end
local function image(parent, content, edge, pos, size)
	local view = Instance.new("ImageLabel")
	view.Name = "TrackerVisual"
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = pos
	view.Size = size
	view.BackgroundTransparency = 1
	view.ScaleType = Enum.ScaleType.Fit
	view.ImageContent = content
	view.ImageRectSize = Vector2.new(edge,edge)
	view.Parent = parent
	return view
end

-- Atlas order: idle, blink, throw, Volley, recoil, flask, rain, mark, splash.
local function tile(view, n)
	view.ImageRectOffset = Vector2.new(2 + n%3*340, 2 + math.floor(n/3)*340)
	view.ImageRectSize = Vector2.new(336,336)
end

function Art.icon(parent, number, scale)
	if not ok then return nil end
	local v = image(parent,atlas,336,UDim2.fromScale(.5,.5),UDim2.fromScale(scale or 1,scale or 1))
	if number == 0 then
		v.ImageRectOffset = Vector2.new(78,2)
		v.ImageRectSize = Vector2.new(193,193)
	else
		tile(v, if number == 1 then 6 else number)
	end
	return v
end

function Art.actor(parent, scale)
	if not ok then return nil end
	local stage = Instance.new("Frame")
	stage.Name = "Tracker"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(.5,.5)
	stage.Position = UDim2.fromScale(.5,.5)
	stage.Size = UDim2.fromScale(scale,scale)
	Instance.new("UIAspectRatioConstraint",stage).AspectRatio = 1
	stage.Parent = parent
	local view = image(stage,atlas,336,UDim2.fromScale(.5,.5),UDim2.fromScale(1,1))
	view.AnchorPoint = Vector2.new(.5,1)
	local clip, age, rate = "Idle",0,1
	local function draw(dt)
		age += dt*rate
		local t = age
		local id,x,y,r,s = 0,0,0,0,1
		if clip == "Attack" and t < .64 then
			if t < .16 then
				x,r = .045*t/.16,8*t/.16
			elseif t < .5 then
				id,x,r = 2,-.085*math.sin((t-.16)*9),-3
			else
				r = -4*(.64-t)/.14
			end
		elseif clip == "Ability" and t < .86 then
			if t < .16 then
				id,y = 1,.025*math.sin(t*20)
			else
				id,y = 3,-.077*math.sin((t-.16)*math.pi/.7)
			end
		elseif clip == "Hit" and t < .38 then
			local f = math.sin(t*math.pi/.38)
			id,x,y,r = 4,.095*f,-.033*f,7*f
		else
			clip = "Idle"
			local cycle = t%2.8
			id = if cycle > 2.52 and cycle < 2.64 then 1 else 0
			s = 1+.012*math.sin(cycle*math.pi/1.4)
			r = .85*math.sin(cycle*math.pi/1.4)
		end
		tile(view,id)
		view.Size = UDim2.fromScale(s,s)
		view.Position = UDim2.fromScale(.5+x,1+y)
		view.Rotation = r
	end
	draw(0)
	local connection = run.RenderStepped:Connect(draw)
	stage.Destroying:Once(function() connection:Disconnect() end)
	return {play=function(name,speed)
		clip,age,rate = name,0,speed or 1
		draw(0)
	end}
end

function Art.cast(field,src,dest,move,speed)
	local volley = move == "Volley"
	local delayTime = if volley then .31 else .19
	local travel = .24
	task.delay(delayTime/speed,function()
		if not field.Parent or not src.Parent or not dest.Parent then return end
		local function center(body)
			return body.AbsolutePosition + body.AbsoluteSize*.5 - field.AbsolutePosition
		end
		local d = math.clamp(dest.AbsoluteSize.Y*.8,24,90)
		local finish = center(dest)
		local start = if volley then finish + Vector2.new(d,-d*1.7) else center(src)
		local v = Art.icon(field,if volley then 6 else 5)
		v.ZIndex = 12
		v.Size = UDim2.fromOffset(d,d)
		local began = os.clock()
		local c
		c = run.RenderStepped:Connect(function()
			if not v.Parent then c:Disconnect() return end
			local t = math.min(1,(os.clock()-began)*speed/travel)
			local p = start:Lerp(finish,t)
			if not volley then
				p -= Vector2.new(0,d*3*t*(1-t))
				v.Rotation = t*320
			end
			v.Position = UDim2.fromOffset(p.X,p.Y)
			if t >= 1 then
				c:Disconnect()
				tile(v,8)
				v.Rotation = 0
				tween:Create(v,TweenInfo.new(.24/speed),{ImageTransparency=1,Size=UDim2.fromOffset(d*1.6,d*1.6)}):Play()
				game:GetService("Debris"):AddItem(v,.27/speed)
			end
		end)
	end)
	return (delayTime+travel)/speed
end
return Art
