--!strict
-- The battlefield picture and the interface icons. Sources and the build script are in the vault:
-- Riftfall Vault/05 Art and Audio/Assets/Interface

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local InterfaceArt = {}

local CELL = 128
local ORDER = {
	"Gold", "Gems", "Cores", "Modes",
	"Units", "Social", "Events", "Campaign",
	"Summon", "Rewards", "Settings", "Attack",
	"Auto", "Speed", "Lock", "End",
	"Shadow", "Ring",
}

local keep = {} -- pictures stay loaded only while something refers to them
local function load(key: string, width: number, height: number): Content?
	local ok, result = pcall(function()
		local index = require(script:WaitForChild("Index")) :: any
		local pieces = {}
		for i = 1, index[key] do
			pieces[i] = require(script:WaitForChild(key .. i)) :: any
		end
		local packed = EncodingService:Base64Decode(buffer.fromstring(table.concat(pieces)))
		local rgba = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(rgba) == width * height * 4, "Wrong picture size")
		local size = Vector2.new(width, height)
		local image = assert(AssetService:CreateEditableImage({ Size = size }), "Image memory unavailable")
		image:WritePixelsBuffer(Vector2.zero, size, rgba)
		table.insert(keep, image)
		return Content.fromObject(image)
	end)
	if not ok then
		warn("Interface picture " .. key .. " is unavailable: " .. tostring(result))
		return nil
	end
	return result
end

local field = load("Field", 1024, 576)
local icons = load("Icons", 512, 640)

-- Fills the parent, cropped to fit any screen shape.
function InterfaceArt.battlefield(parent: Instance): ImageLabel
	local view = Instance.new("ImageLabel")
	view.Name = "Battlefield"
	view.Size = UDim2.fromScale(1, 1)
	view.BorderSizePixel = 0
	view.BackgroundColor3 = Color3.fromRGB(45, 110, 104)
	view.ScaleType = Enum.ScaleType.Crop
	view.ZIndex = -5
	if field then
		view.ImageContent = field
	end
	view.Parent = parent
	return view
end

function InterfaceArt.icon(name: string, props: { [string]: any }?): ImageLabel
	local index = (table.find(ORDER, name) or 1) - 1
	local view = Instance.new("ImageLabel")
	view.Name = "Icon"
	view.BackgroundTransparency = 1
	view.ScaleType = Enum.ScaleType.Fit
	if icons then
		view.ImageContent = icons
		view.ImageRectSize = Vector2.new(CELL, CELL)
		view.ImageRectOffset = Vector2.new(index % 4 * CELL, math.floor(index / 4) * CELL)
	end
	for key, value in props or {} do
		(view :: any)[key] = value
	end
	return view
end

return InterfaceArt
