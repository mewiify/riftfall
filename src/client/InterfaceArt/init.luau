--!strict
-- The battlefield, legacy fallback and two chibi sheets. See art/Pack.ps1 for the icon build.

local EncodingService = game:GetService("EncodingService")

local Fields = require(script.Parent:WaitForChild("Battlefields"))
local InterfaceArt = {}

local CELL = 128
local ORDER = {
	"Gold", "Gems", "Cores", "Modes",
	"Units", "Social", "Events", "Campaign",
	"Summon", "Rewards", "Settings", "Attack",
	"Auto", "Speed", "Lock", "End",
	"Shadow", "Ring", "Back",
}

-- Art and packing script live in art/. Core and supplemental atlases share one cache.
local chibi = require(script:WaitForChild("ChibiIndex")) :: any
local modes: { [string]: number } = { Tower = 0, BossChallenge = 1, DuoTower = 2 }
local cells: { [string]: number } = {}
for i, name in chibi.Extra do cells[name] = i - 1 end
local keep = {} -- pictures stay loaded only while something refers to them
local function load(key: string, width: number, height: number): Content?
	local ok, result = pcall(function()
		local index = if chibi[key] then chibi else require(script:WaitForChild("Index")) :: any
		local pieces = {}
		for i = 1, index[key] do
			pieces[i] = require(script:WaitForChild(key .. i)) :: any
		end
		local packed = EncodingService:Base64Decode(buffer.fromstring(table.concat(pieces)))
		local rgba = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(rgba) == width * height * 4, "Wrong picture size")
		local size = Vector2.new(width, height)
		local image = assert(require(script.Parent:WaitForChild("ImageMemory")).create(size, "Interface icons"), "Image memory unavailable")
		image:WritePixelsBuffer(Vector2.zero, size, rgba)
		-- The approved backpack fits the unused fourth 192px cell on the mode row.
		-- Keep the ordinary 64px inventory icon for small controls.
		if key == "ChibiExtra" then
			local tile = script:FindFirstChild("Expeditions")
			if tile and tile:IsA("ModuleScript") then
				local ok = pcall(function()
					local packedIcon = EncodingService:Base64Decode(buffer.fromstring(require(tile)))
					local icon = EncodingService:DecompressBuffer(packedIcon, Enum.CompressionAlgorithm.Zstd)
					image:WritePixelsBuffer(Vector2.new(576,832), Vector2.new(192,192), icon)
				end)
				if ok then modes.Expeditions = 3 end
			end
		end
		if key == "Field" then Fields.attach(image) end
		table.insert(keep, image)
		return Content.fromObject(image)
	end)
	if not ok then
		warn("Interface picture " .. key .. " is unavailable: " .. tostring(result))
		return nil
	end
	return result
end

load("Field", 1024, 576)
local ivory = load("ChibiMain", 512, 640)
local icons = ivory or load("Icons", 512, 640)
local extra = load("ChibiExtra", 832, 1024)

-- Reworked passives keep the hero's old passive icon until they get their own.
local SAME: { [string]: string } = { PoisonHeals = "SpreadPoison", MarkAfterChill = "FreezeChilled" }

function InterfaceArt.hasIcon(key: string): boolean
	local name = SAME[key] or key
	return (icons ~= nil and table.find(ORDER, name) ~= nil) or (extra ~= nil and (cells[name] ~= nil or modes[name] ~= nil))
end

-- Fills the parent, cropped to fit any screen shape.
function InterfaceArt.battlefield(parent: Instance): ImageLabel
	local view = Instance.new("ImageLabel")
	view.Name = "Battlefield"
	view.Size = UDim2.fromScale(1, 1)
	view.BorderSizePixel = 0
	view.BackgroundColor3 = Color3.fromRGB(45, 110, 104)
	view.ScaleType = Enum.ScaleType.Crop
	view.ZIndex = -5
	view.Parent = parent
	Fields.follow(view) -- sets the picture now and for every fight
	return view
end

function InterfaceArt.icon(key: string, props: { [string]: any }?): ImageLabel
	local name = SAME[key] or key
	local base = if name == "Back" and not ivory then nil else table.find(ORDER, name)
	local mode = modes[name]
	local index = if base then base - 1 else mode or cells[name]
	local sheet = if base then icons else extra
	local cell = if base then CELL elseif mode then 192 else 64
	local columns = if base then 4 elseif mode then 4 else 13
	local top = if mode then 832 else 0
	local view = Instance.new("ImageLabel")
	view.Name = "Icon"
	view.BackgroundTransparency = 1
	view.ScaleType = Enum.ScaleType.Fit
	view:SetAttribute("IconKey", name)
	if sheet and index ~= nil then
		view.ImageContent = sheet
		view.ImageRectSize = Vector2.new(cell, cell)
		view.ImageRectOffset = Vector2.new(index % columns * cell, top + math.floor(index / columns) * cell)
	end
	for prop, value in props or {} do
		(view :: any)[prop] = value
	end
	return view
end

return InterfaceArt
