-- Draws the cutscene as layers of soft pictures. Every frame lists its layers back to front,
-- and the labels are reused, so nothing is created after the first few frames.
-- Positions use a 1600 x 900 stage centered on the screen. On a tall screen the stage shrinks to fit.
local art=require(script.Parent.GateArt)
local px=UDim2.fromOffset
local white=Color3.new(1,1,1)
local STAGE_W,STAGE_H,NARROW=1600,900,880
return function(root)
	local L={k=1,w=1,h=1,hw=800,hh=450}
	local pools={}
	local z=0
	local function take(kind)
		local pool=pools[kind]
		if not pool then pool={used=0,list={}} pools[kind]=pool end
		pool.used+=1
		local item=pool.list[pool.used]
		if not item then
			local gui
			if kind=="Fill" then
				gui=Instance.new("Frame")
				gui.Name="Fill"
				gui.BorderSizePixel=0
				gui.Size=UDim2.fromScale(1,1)
			else
				gui=art.image(kind)
			end
			gui.Parent=root
			item={gui=gui,z=-1,shown=true}
			pool.list[pool.used]=item
		end
		z+=1
		if item.z~=z then item.z=z item.gui.ZIndex=z end
		if not item.shown then item.shown=true item.gui.Visible=true end
		return item
	end
	function L.begin()
		local size=root.AbsoluteSize
		L.w,L.h=math.max(1,size.X),math.max(1,size.Y)
		L.k=math.min(L.h/STAGE_H,L.w/NARROW)
		L.hw,L.hh=L.w/L.k/2,L.h/L.k/2
		z=0
		for _,pool in pools do pool.used=0 end
	end
	function L.at(x,y)
		return px(L.w/2+(x-STAGE_W/2)*L.k,L.h/2+(y-STAGE_H/2)*L.k)
	end
	-- Center, size, turn in radians, opacity and tint.
	function L.draw(id,x,y,w,h,turn,alpha,color)
		if alpha<=.004 or w<=0 or h<=0 then return end
		local item=take(id)
		local gui=item.gui
		gui.Position=L.at(x,y)
		gui.Size=px(w*L.k,h*L.k)
		gui.Rotation=math.deg(turn)
		gui.ImageTransparency=1-math.min(1,alpha)
		color=color or white
		if item.color~=color then item.color=color gui.ImageColor3=color end
	end
	function L.sky(zoom,dx,dy)
		local gui=take("Sky").gui
		gui.ScaleType=Enum.ScaleType.Crop
		gui.Position=px(L.w/2+dx*L.k,L.h/2+dy*L.k)
		gui.Size=px(L.w*zoom,L.h*zoom)
	end
	function L.fill(color,alpha)
		if alpha<=.004 then return end
		local gui=take("Fill").gui
		gui.BackgroundColor3=color
		gui.BackgroundTransparency=1-math.min(1,alpha)
	end
	-- Puts a ready-made object, such as a hero, at this point in the stack.
	function L.place(gui)
		z+=1
		if gui.ZIndex~=z then gui.ZIndex=z end
	end
	function L.finish()
		for _,pool in pools do
			for i=pool.used+1,#pool.list do
				local item=pool.list[i]
				if item.shown then item.shown=false item.gui.Visible=false end
			end
		end
	end
	return L
end
