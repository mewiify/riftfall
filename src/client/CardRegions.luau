-- Keep full resolution, but only allocate the visible card regions on the image heap.
local ImageMemory = require(script.Parent:WaitForChild("ImageMemory"))
local function makeRegionCache(decode, owner)
	local pages, items = {}, {}
	local warned = false
	local function acquire(name, id, rect)
		local entry = items[id]
		if not entry then
			local page = pages[name]
			if not page then
				local data, stride = decode(name)
				page = {pixels=data, stride=stride}
				pages[name] = page
				task.delay(1, function()
					if pages[name] == page then pages[name] = nil end
				end)
			end
			entry = items[id]
			if not entry then
				local w,h = rect[4],rect[5]
				local size = Vector2.new(w,h)
				local rgba = buffer.create(w*h*4)
				for row=0,h-1 do
					buffer.copy(rgba,row*w*4,page.pixels,((rect[3]+row)*page.stride+rect[2])*4,w*4)
				end
				-- CreateEditableImage returns nil when the device's image memory is full. Draw nothing for this
				-- card instead of stopping the hub or the summon screen, and try again next time it is shown.
				local image = ImageMemory.create(size, (owner or "Cards").." "..tostring(id))
				if not image then
					if not warned then
						warned = true
						warn("Card memory unavailable, some cards are drawn blank")
					end
					return Content.none, function() end
				end
				image:WritePixelsBuffer(Vector2.zero,size,rgba)
				entry = {image=image,source=Content.fromObject(image),count=0}
				items[id] = entry
			end
		end
		entry.count += 1
		return entry.source, function()
			entry.count -= 1
			if entry.count == 0 then
				task.defer(function()
					if items[id] == entry and entry.count == 0 then
						items[id] = nil
						ImageMemory.free(entry.image)
					end
				end)
			end
		end
	end
	return acquire
end
return makeRegionCache
