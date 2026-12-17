--!strict
-- Battlefield pictures. The chapters share one texture, and only the selected scene is loaded.
-- The older picture (Tower and Boss Challenge) keeps its own texture, so it can never show up in
-- place of a chapter.
local AssetService = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local Campaign = require(game:GetService("ReplicatedStorage").Shared.Progression.Campaign)
local scenes = require(script:WaitForChild("Index")) :: {{name: string, parts: number}}
local size = Vector2.new(1024, 576)
local image: EditableImage? = nil -- the chapter texture
local older: Content? = nil
local view: ImageLabel? = nil -- the battlefield behind a fight
local current = 0 -- chapter in the texture, 0 = none yet
local active = 1 -- scene of the latest fight, 0 = the older picture. Chapter 1 until a fight starts.
local requested = 0
local Fields = { scenes = scenes }

local function pixels(n: number): buffer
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

-- Puts a chapter in the shared texture.
local function show(n: number): Content?
	requested = n
	if n ~= current then
		local ok, reason = pcall(function()
			local rgba = pixels(n)
			-- A new fight or a different chapter may be selected while chunks arrive.
			if requested ~= n then return end
			local target = image or assert(AssetService:CreateEditableImage({ Size = size }), "Image memory unavailable")
			target:WritePixelsBuffer(Vector2.zero, size, rgba)
			image, current = target, n
		end)
		if not ok then warn("Battlefield " .. n .. " unavailable: " .. tostring(reason)) end
	end
	return if n == current and image then Content.fromObject(image) else nil
end

-- Draws the scene of the latest fight. The older picture also covers for a chapter that fails to load.
local function showActive(): Content?
	local n = active
	local content = if n == 0 then older else show(n)
	if view and active == n and (content or requested == n) then
		local picture = content or older
		if picture then view.ImageContent = picture end
	end
	return content
end

function Fields.attach(texture: EditableImage)
	older = Content.fromObject(texture)
end

function Fields.follow(label: ImageLabel)
	view = label
	task.spawn(showActive)
end

function Fields.chapter(index: number?): number
	local stage = index and Campaign[index]
	local n = if stage then tonumber(stage.name:match("^(%d+)%-")) else nil
	return if n and scenes[n] then n else 0
end

function Fields.battle(mode: string, index: number?)
	active = if mode == "tutorial" then 1 elseif mode == "campaign" then Fields.chapter(index) else 0
	showActive()
end

-- A chapter for the campaign screen, or no number to go back to the latest fight.
function Fields.preview(n: number?): Content?
	if n and n ~= 0 then return show(n) end
	return showActive()
end

return Fields
