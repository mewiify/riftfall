-- Ivory and gold Moonfall title card. Source and packer in art/Hub. One client texture shared across redraws.
local Encoding = game:GetService("EncodingService")
local pos, hex = UDim2.fromOffset, Color3.fromHex
local atlas

local function loadAtlas()
 local parts = {}
 for i=1,3 do
  parts[i] = require(script.Parent:WaitForChild("Moonfall"..i, 5))
 end
 local pixels = Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(table.concat(parts))), Enum.CompressionAlgorithm.Zstd)
 local size = Vector2.new(816,408)
 assert(buffer.len(pixels)==size.X*size.Y*4, "Incorrect Moonfall sheet size")
 local image = assert(require(script.Parent.Parent:WaitForChild("ImageMemory")).create(size, "Moonfall title"), "Title memory unavailable")
 image:WritePixelsBuffer(Vector2.zero,size,pixels)
 return Content.fromObject(image)
end

local function engraving(parent,name,origin,size,x,y,w,h,angle)
 local art = Instance.new("ImageLabel")
 art.Name = name
 art.AnchorPoint = Vector2.new(.5,.5)
 art.Position = pos(x,y)
 art.Size = pos(w,h)
 art.BackgroundTransparency = 1
 art.ImageContent = atlas
 art.ImageRectOffset = origin
 art.ImageRectSize = size
 art.ScaleType = Enum.ScaleType.Fit
 art.Rotation = angle
 art.ZIndex = 3
 art.Parent = parent
end

return function(panel,w,h)
 if atlas == nil then
  local ok,result = pcall(loadAtlas)
  if not ok then warn("Moonfall unavailable: "..tostring(result)) end
  atlas = ok and result or false
 end
 local width = math.min((h-20)*4.08,w-38)
 local wing = math.min(260,(w-width)/2-14)
 local point = ColorSequenceKeypoint.new
 local sky = panel:FindFirstChildOfClass("UIGradient")
 sky.Rotation = 0
 sky.Color = ColorSequence.new({
  point(0,hex("0D172E")),point(.17,hex("192747")),point(.36,hex("272649")),
  point(.5,hex("302B54")),point(.64,hex("272649")),point(.83,hex("192747")),
  point(1,hex("0D172E")),
 })
 local inset = panel.Inset
 inset.BackgroundColor3 = Color3.new(1,1,1)
 inset.BackgroundTransparency = 0
 local shade = Instance.new("UIGradient")
 shade.Rotation = 90
 shade.Color = ColorSequence.new(hex("879ACC"),hex("080E22"))
 local key = NumberSequenceKeypoint.new
 shade.Transparency = NumberSequence.new({key(0,.8),key(.1,.92),key(.44,1),key(.88,.6),key(1,.45)})
 shade.Parent = inset
 local rim = inset:FindFirstChildOfClass("UIStroke")
 if rim then
  rim.Color = Color3.new(1,1,1)
  rim.Transparency = .16
  local trim = Instance.new("UIGradient")
  trim.Color = ColorSequence.new({
   point(0,hex("FFE1A0")),point(.22,hex("94703D")),point(.5,hex("F3D4A0")),
   point(.78,hex("94703D")),point(1,hex("FFE1A0")),
  })
  trim.Parent = rim
 end

 if not atlas then
  local fallback = Instance.new("TextLabel")
  fallback.Name = "Riftfall"
  fallback.Text = "Riftfall"
  fallback.FontFace = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Bold) -- UIKit.TITLE_FONT
  fallback.TextColor3 = hex("FFE6B3")
  fallback.TextScaled = true
  fallback.BackgroundTransparency = 1
  fallback.Position = UDim2.fromScale(.3,.19)
  fallback.Size = UDim2.fromScale(.4,.62)
  fallback.ZIndex = 3
  fallback.Parent = panel
  return
 end
 -- On narrow panels the orbital lines would render below one pixel.
 if wing >= 48 and wing < 155 then
  for _,x in { (w-width)/4, w-(w-width)/4 } do
   local rule = Instance.new("Frame")
   rule.Name = "GoldRule"
   rule.AnchorPoint = Vector2.new(.5,.5)
   rule.Position = pos(x,h/2)
   rule.Size = pos(wing*.7,3)
   rule.BackgroundColor3 = hex("D8B374")
   rule.BorderSizePixel = 0
   rule.ZIndex = 3
   rule.Parent = panel
   local jewel = rule:Clone()
   jewel.Name = "Diamond"
   jewel.BackgroundColor3 = hex("FFE2A6")
   jewel.Rotation = 45
   jewel.Size = pos(11,11)
   jewel.Parent = panel
  end
 elseif wing >= 155 then
  local origin,size = Vector2.new(0,204),Vector2.new(500,200)
  local x = 9+(w-width-18)/4
  engraving(panel,"WestOrbit",origin,size,x,h/2,wing,wing/2.5,0)
  engraving(panel,"EastOrbit",origin,size,w-x,h/2,wing,wing/2.5,180)
 end
 engraving(panel,"Moonfall",Vector2.zero,Vector2.new(816,200),w/2,h/2,width,width/4.08,0)
end
