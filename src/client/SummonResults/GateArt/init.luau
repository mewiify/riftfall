-- Pictures for the summon gate. Sources and the packing script are in art/Summon/Gate.
-- To load a sheet from an uploaded image instead of the packed copy, put its Roblox image ID here.
local IDS={GateOuter=0,GateInner=0,GateLit=0,GateLines=0,GateSeal=0,GateGlow=0}
local LINGER=20 -- seconds a sheet stays loaded, so a quick repeat pull doesn't unpack it again
local encoding=game:GetService("EncodingService")
local index=require(script:WaitForChild("Index"))
local Art={all={"GateGlow","GateOuter","GateInner","GateLit","GateLines","GateSeal","Sky"}}
local pages={}
local function unpack(folder,name,spec)
	local pieces={}
	for i=1,spec[3] do pieces[i]=require(folder:WaitForChild(name..i,8)) end
	local data=encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(table.concat(pieces))),Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(data)==spec[1]*spec[2]*4,"Wrong picture size: "..name)
	return data
end
local ImageMemory=require(script.Parent.Parent:WaitForChild("ImageMemory"))
local function picture(w,h,data,name)
	local size=Vector2.new(w,h)
	local image=assert(ImageMemory.create(size,"Summon gate "..(name or "?")),"Picture memory unavailable")
	image:WritePixelsBuffer(Vector2.zero,size,data)
	return image
end
local function load(name)
	if name=="Sky" then
		-- The painted night sky already ships with the hub. Copy out that part of its sheet.
		local hub=script.Parent.Parent:WaitForChild("HubView")
		local kit=require(hub:WaitForChild("SheetIndex"))
		local spec,rect=kit.Sheets.Kit,kit.Rects.Astral
		local from=unpack(hub,"Kit",spec)
		local w,h=rect[4],rect[5]
		local data=buffer.create(w*h*4)
		for row=0,h-1 do buffer.copy(data,row*w*4,from,((rect[3]+row)*spec[1]+rect[2])*4,w*4) end
		return picture(w,h,data,"Sky")
	end
	local spec=index.Sheets[name]
	return picture(spec[1],spec[2],unpack(script,name,spec),name)
end
-- Loads one sheet and returns the function that lets it go again.
function Art.retain(name)
	local page=pages[name]
	if not page then
		local id=IDS[name] or 0
		page={count=0,stamp=0}
		if id>0 then
			page.content=Content.fromAssetId(id)
		else
			page.image=load(name)
			page.content=Content.fromObject(page.image)
		end
		pages[name]=page
	end
	page.count+=1
	page.stamp+=1
	local held=true
	return function()
		if not held then return end
		held=false
		page.count-=1
		page.stamp+=1
		local stamp=page.stamp
		task.delay(LINGER,function()
			if page.count>0 or page.stamp~=stamp or pages[name]~=page then return end
			pages[name]=nil
			if page.image then ImageMemory.free(page.image) end
		end)
	end
end
-- A picture by name. Its sheet must be retained first.
function Art.image(id)
	local label=Instance.new("ImageLabel")
	label.Name=id
	label.BackgroundTransparency=1
	label.BorderSizePixel=0
	label.AnchorPoint=Vector2.new(.5,.5)
	label.ScaleType=Enum.ScaleType.Stretch
	if id=="Sky" then
		label.ImageContent=pages.Sky.content
	else
		local r=assert(index.Rects[id],id)
		label.ImageContent=pages[r[1]].content
		label.ImageRectOffset=Vector2.new(r[2],r[3])
		label.ImageRectSize=Vector2.new(r[4],r[5])
	end
	return label
end
return Art
