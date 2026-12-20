--!strict
-- One place that makes and frees every EditableImage, so we can see who holds Roblox's image memory.
-- create() returns nil when the device's budget is full (it never errors); free() releases one.
-- When a create fails, the warning lists the biggest holders, so a leak names itself in the Output.
-- In Studio, ImageMemory.report() prints the same list (also bound to the dev panel).

local AssetService = game:GetService("AssetService")

local ImageMemory = {}

type Entry = { tag: string, bytes: number }
local live: { [EditableImage]: Entry } = {}
local lastWarn = 0

function ImageMemory.summary(limit: number?): string
	local byTag: { [string]: { count: number, bytes: number } } = {}
	local total, count = 0, 0
	for _, e in live do
		local t = byTag[e.tag] or { count = 0, bytes = 0 }
		t.count += 1
		t.bytes += e.bytes
		byTag[e.tag] = t
		total += e.bytes
		count += 1
	end
	local rows = {}
	for tag, t in byTag do
		table.insert(rows, { tag = tag, count = t.count, bytes = t.bytes })
	end
	table.sort(rows, function(a, b)
		return a.bytes > b.bytes
	end)
	local lines = { string.format("%d images, %.1f MB", count, total / 1048576) }
	for i, r in rows do
		if i > (limit or 12) then
			break
		end
		table.insert(lines, string.format("  %.1f MB  x%d  %s", r.bytes / 1048576, r.count, r.tag))
	end
	return table.concat(lines, "\n")
end

function ImageMemory.report()
	print("[ImageMemory] " .. ImageMemory.summary(40))
end

-- Studio: keep the live list on this script's "Summary" attribute, readable from the command bar or Properties.
local studio = game:GetService("RunService"):IsStudio()
local pending = false
local function changed()
	if not studio or pending then
		return
	end
	pending = true
	task.delay(1, function()
		pending = false
		script:SetAttribute("Summary", ImageMemory.summary(40))
	end)
end

function ImageMemory.create(size: Vector2, tag: string): EditableImage?
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not image then
		if os.clock() - lastWarn > 10 then
			lastWarn = os.clock()
			warn("[ImageMemory] out of image memory making " .. tag .. ". Holding: " .. ImageMemory.summary())
		end
		return nil
	end
	live[image] = { tag = tag, bytes = size.X * size.Y * 4 }
	changed()
	return image
end

function ImageMemory.free(image: EditableImage?)
	if not image then
		return
	end
	live[image] = nil
	image:Destroy()
	changed()
end

return ImageMemory
