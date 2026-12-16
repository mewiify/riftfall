-- Local preview. Shared full-resolution textures, no upload, networking or asset IDs.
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
    assert(buffer.len(rgba) == edge * edge * 4, "Invalid Pyre atlas length")
    local size = Vector2.new(edge, edge)
    local image = assert(assets:CreateEditableImage({Size = size}), "Image memory unavailable")
    image:WritePixelsBuffer(Vector2.zero, size, rgba)
    textures[key] = image
    return Content.fromObject(image)
end
local ok, frames, icons = pcall(function()
    local sheets = {}
    for _, key in {"Idle","Attack","Ability","Hit"} do
        sheets[key] = decode(key,1024)
    end
    return sheets, decode("Icons", 512)
end)
Art.ready = ok
if not ok then warn("Pyre art unavailable. Using the original controls. ", frames) end

local function image(parent, content, edge, pos, size)
    local view = Instance.new("ImageLabel")
    view.Name = "PyreVisual"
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

-- 0 face, 1 Flare, 2 Detonate, 3 Strike
function Art.icon(parent, number, scale)
    if not ok then return nil end
    local view = image(parent, icons, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1,scale or 1))
    view.ImageRectOffset = Vector2.new(number % 2 * 256, math.floor(number / 2) * 256)
    return view
end

local clips = {
    Idle = {"Idle",2.4}, Attack = {"Attack",.67}, Ability = {"Ability",.82}, Hit = {"Hit",.4},
}
function Art.actor(parent, scale)
    if not ok then return nil end
    local view = image(parent, frames.Idle, 256, UDim2.fromScale(.5,.5), UDim2.fromScale(scale or 1, scale or 1))
    local track = clips.Idle
    local speed, time, last = 1,0,-1
    local actor = {}
    function actor.play(name, rate)
        track = clips[name] or clips.Idle
        speed, time, last = rate or 1, 0, -1
    end
    local conn = run.RenderStepped:Connect(function(dt)
        time += dt * speed
        if time >= track[2] then
            time = time % track[2]
            track, speed, last = clips.Idle, 1, -1
        end
        local i = math.floor(time * 16 / track[2])
        if i ~= last then
            if last == -1 then view.ImageContent = frames[track[1]] end
            view.ImageRectOffset = Vector2.new(i % 4 * 256, math.floor(i / 4) * 256)
            last = i
        end
    end)
    view.Destroying:Once(function() conn:Disconnect() end)
    return actor
end

function Art.cast(field, src, dest, move, speed)
    if not ok or not src or not dest then return end
    local symbol = if move == "Flare" then 1 elseif move == "Detonate" then 2 else 3
    local delayTime = if symbol == 3 then .285 else .52
    local function center(body)
        return body.AbsolutePosition + body.AbsoluteSize * .5 - field.AbsolutePosition
    end
    local start = center(src) + Vector2.new(src.AbsoluteSize.X*.32,0)
    local finish = center(dest)
    local d = math.clamp(dest.AbsoluteSize.Y*.88,24,92)
    task.delay(delayTime / speed, function()
        if not src.Parent or not dest.Parent or not field.Parent then return end
        local v = Art.icon(field,symbol)
        if not v then return end
        v.ZIndex = 12
        v.Size = UDim2.fromOffset(d,d)
        if symbol ~= 3 then start = finish + Vector2.new(0, d*.22) end
        v.Position = UDim2.fromOffset(start.X,start.Y)
        local fly = tween:Create(v,TweenInfo.new(.18/speed,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
            Position = UDim2.fromOffset(finish.X,finish.Y),
            Rotation = if symbol == 2 then 110 else 0,
        })
        fly.Completed:Once(function()
            if not v.Parent then return end
            local fade = tween:Create(v,TweenInfo.new(.15/speed),{ImageTransparency=1,Size=UDim2.fromOffset(d*1.45,d*1.45)})
            fade:Play()
            game:GetService("Debris"):AddItem(v,.2)
        end)
        fly:Play()
    end)
end
return Art

