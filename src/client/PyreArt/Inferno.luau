-- Pyre's Detonate, drawn from Gabr's video (art/HeroSheets/Pyre/Inferno). Two versions:
-- "battle" is squeezed so the dome bursts exactly when the damage lands,
-- "full" is the whole clip at its own speed, for the hero page.
local run = game:GetService("RunService")
local provider = game:GetService("ContentProvider")
local images = require(script.Parent.Parent:WaitForChild("ArtImages"))
local Frames = require(script.Parent:WaitForChild("InfernoFrames"))

local Inferno = {}
local SETS = { battle = { Frames.battle, "PyreInfernoBattle" }, full = { Frames.full, "PyreInfernoFull" } }

-- Battle version. Seconds are at normal speed.
local AFTER = 0.8 -- how long the dome plays and burns away after the hit
local WIDTH = 3600 -- the video picture's width in artboard pixels, where one character is about 1300 tall
local FLOOR = 0.61 -- how far down the video's picture the ground is
-- Hero page version.
local FADE_IN, FADE_OUT = 0.25, 0.35

-- False until every sheet of that version has been uploaded and has its ID in ArtImages.
function Inferno.available(name)
	return #images.sequence(SETS[name][2]) == SETS[name][1].sheets
end

-- Shows one drawing at a time inside parent. Each sheet keeps its own label, so changing sheet never flickers.
local function drawer(parent, name)
	local data, sheets = SETS[name][1], images.sequence(SETS[name][2])
	local views, current = {}, nil
	-- left, top, scale: where the whole picture sits, in pixels
	return function(index, left, top, scale, alpha)
		local d = data.drawings[index]
		local view = d and views[d[1]]
		if d and not view then
			view = Instance.new("ImageLabel")
			view.Name = "Sheet" .. d[1]
			view.BackgroundTransparency = 1
			view.ScaleType = Enum.ScaleType.Stretch
			view.ImageContent = sheets[d[1]]
			view.ZIndex = 2
			view.Parent = parent
			views[d[1]] = view
		end
		if current and current ~= view then current.Visible = false end
		current = view
		if not d then return end
		view.ImageRectOffset = Vector2.new(d[2], d[3])
		view.ImageRectSize = Vector2.new(d[4], d[5])
		view.Position = UDim2.fromOffset(left + d[6] * scale, top + d[7] * scale)
		view.Size = UDim2.fromOffset(d[4] * scale, d[5] * scale)
		view.ImageTransparency = 1 - alpha
		view.Visible = true
	end
end

-- Seconds the battle version lasts when its hit lands at the given second.
function Inferno.length(hit)
	return hit + AFTER
end

-- Battle version. Returns a function that draws the moment t into layer, with the ground at feet.
-- hit: the second the damage lands. unit: screen pixels per artboard pixel. dy: the layer's own offset.
function Inferno.battle(layer, hit)
	local data = Frames.battle
	local draw = drawer(layer, "battle")
	local before = data.hit - 1
	local after = #data.drawings - before
	return function(t, unit, feet, dy)
		local index
		if t < hit then
			index = math.floor(t / hit * before) + 1
		else
			index = data.hit + math.min(math.floor((t - hit) / AFTER * after), after - 1)
		end
		-- The canvas is larger than the video's picture, so the pillar and dome can rise past its top.
		local place = Frames.picture
		local side = WIDTH * unit / place.width
		draw(index, feet.X - side * (place.left + place.width / 2), feet.Y + dy - side * (place.top + place.height * FLOOR), side / data.size, 1)
	end
end

local playing = setmetatable({}, { __mode = "k" }) -- field -> function that stops its clip

function Inferno.stop(field)
	if playing[field] then playing[field]() end
end

-- Fetch the full version's sheets ahead of time, so the first play does not wait for them.
local state = "none"
function Inferno.preload()
	if not Inferno.available("full") then return end
	if state == "none" then
		state = "loading"
		local list = {}
		for _, sheet in images.sequence(SETS.full[2]) do
			table.insert(list, sheet.Uri)
		end
		pcall(provider.PreloadAsync, provider, list)
		state = "ready"
	end
	while state == "loading" do task.wait() end
end

-- Hero page version: the whole clip over its own dark backdrop. Returns false if it can't play.
function Inferno.cinema(field)
	if not Inferno.available("full") then return false end
	Inferno.stop(field)
	local data = Frames.full
	local length = (#data.show + #data.wash) / Frames.FPS

	local screen = Instance.new("Frame")
	screen.Name = "PyreInferno"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BorderSizePixel = 0
	screen.BackgroundColor3 = Frames.backdrop[1][2]
	screen.ZIndex = 20
	screen.ClipsDescendants = true
	-- The whole square canvas, as large as fits. The backdrop carries on around it.
	local picture = Instance.new("Frame")
	picture.Name = "Picture"
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(1, 1)
	picture.BorderSizePixel = 0
	picture.BackgroundColor3 = Color3.new(1, 1, 1)
	picture.ClipsDescendants = true
	Instance.new("UIAspectRatioConstraint", picture).AspectRatio = 1
	local stops = {}
	local place = Frames.picture
	for i, stop in Frames.backdrop do
		stops[i] = ColorSequenceKeypoint.new(place.top + stop[1] * place.height, stop[2])
	end
	table.insert(stops, 1, ColorSequenceKeypoint.new(0, Frames.backdrop[1][2]))
	table.insert(stops, ColorSequenceKeypoint.new(1, Frames.backdrop[#Frames.backdrop][2]))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(stops)
	gradient.Parent = picture
	local below = Instance.new("Frame")
	below.Name = "Below"
	below.Position = UDim2.fromScale(0, 0.5)
	below.Size = UDim2.fromScale(1, 0.5)
	below.BorderSizePixel = 0
	below.BackgroundColor3 = Frames.backdrop[#Frames.backdrop][2]
	below.Parent = screen
	picture.ZIndex = 2
	picture.Parent = screen
	local white = Instance.new("Frame")
	white.Name = "White"
	white.Size = UDim2.fromScale(1, 1)
	white.BorderSizePixel = 0
	white.BackgroundColor3 = Frames.white
	white.BackgroundTransparency = 1
	white.ZIndex = 3
	white.Parent = screen
	screen.Parent = field

	local draw = drawer(picture, "full")
	local t = 0
	local connection
	local function stop()
		if connection then connection:Disconnect() end
		screen:Destroy()
		playing[field] = nil
	end
	playing[field] = stop
	local function step()
		local frame = math.floor(t * Frames.FPS + 1e-4) + 1
		local wash = data.wash[math.min(frame - #data.show, #data.wash)] or 0
		-- Once the picture has gone fully white only the white is left, and it fades to the backdrop.
		local gone = frame > #data.show + 2
		local shown = math.min(math.clamp(t / FADE_IN, 0, 1), math.clamp((length + FADE_OUT - t) / FADE_OUT, 0, 1))
		draw(if gone then 0 else data.show[math.min(frame, #data.show)], 0, 0, picture.AbsoluteSize.X / data.size, shown)
		white.BackgroundTransparency = 1 - wash * shown
		screen.BackgroundTransparency = 1 - shown
		picture.BackgroundTransparency = 1 - shown
		below.BackgroundTransparency = 1 - shown
	end
	task.spawn(function()
		Inferno.preload()
		if playing[field] ~= stop then return end
		step()
		connection = run.PreRender:Connect(function(dt)
			t += dt
			if t >= length + FADE_OUT or not field.Parent then
				stop()
				return
			end
			step()
		end)
	end)
	return true
end

return Inferno
