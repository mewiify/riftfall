--!strict
-- All chapters share the existing battlefield texture. Load only the selected scene.
local Encoding = game:GetService("EncodingService")
local Campaign = require(game:GetService("ReplicatedStorage").Shared.Progression.Campaign)
local scenes = require(script:WaitForChild("Index")) :: {{name: string, parts: number}}
local size = Vector2.new(1024, 576)
local image: EditableImage? = nil
local original: buffer? = nil
local current = 0
local active = 0
local requested = 0
local Fields = { scenes = scenes }

function Fields.attach(texture: EditableImage, pixels: buffer)
	image, original, current = texture, pixels, 0
end

local function pixels(n: number): buffer
	if n == 0 then return assert(original) end
	local parts = {}
	for i = 1, scenes[n].parts do
		local chunk = assert(script:WaitForChild("C" .. n .. "_" .. i, 5), "Missing battlefield data")
		parts[i] = require(chunk :: ModuleScript)
	end
	local data = Encoding:Base64Decode(buffer.fromstring(table.concat(parts)))
	local rgba = Encoding:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == size.X * size.Y * 4, "Invalid battlefield dimensions")
	return rgba
end

local function show(n: number): boolean
	requested = n
	local target = image
	if not target then return false end
	if n == current then return true end
	local ok, reason = pcall(function()
		local rgba = pixels(n)
		-- A new fight or a different chapter may be selected while chunks arrive.
		if requested ~= n then return end
		target:WritePixelsBuffer(Vector2.zero, size, rgba)
		current = n
	end)
	if not ok then
		warn("Battlefield " .. n .. " unavailable: " .. tostring(reason))
		if requested == n and n ~= 0 and current ~= 0 then show(0) end
	end
	return ok and current == n
end

function Fields.chapter(index: number?): number
	local stage = index and Campaign[index]
	local n = if stage then tonumber(stage.name:match("^(%d+)%-")) else nil
	return if n and scenes[n] then n else 0
end

function Fields.battle(mode: string, index: number?)
	active = if mode == "tutorial" then 1 elseif mode == "campaign" then Fields.chapter(index) else 0
	show(active)
end

function Fields.preview(n: number?): Content?
	if show(n or active) and image then return Content.fromObject(image) end
	return nil
end

return Fields
