--!strict
-- The player's own Roblox avatar, in 3D, inside a 2D screen (Earl, 2026-12-18: "the only 3d part of the game").
-- It is built from their HumanoidDescription as an R15 rig, stands in a WorldModel inside a ViewportFrame so an
-- Animator can play R15 animations, and is lit and framed from the waist up. If the avatar can't load (no
-- connection, a slow device, a timeout), it shows their 2D headshot instead, so the scene never waits on it.
--
-- local view = PlayerAvatarView.new(frame)  -- fills `frame`, waist up
-- PlayerAvatarView.new(frame, { full = true }) -- head to toe, for a standing speaker
-- view:play("talk")                        -- "idle" (always looping), "talk", "wave", "land"
-- view:setActive(false)                    -- stops the animations while the frame is hidden
-- view:destroy()

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local PlayerAvatarView = {}
PlayerAvatarView.__index = PlayerAvatarView

-- Roblox's own R15 animations, the ones every avatar uses by default.
local ANIMATIONS = {
	idle = "rbxassetid://507766666",
	talk = "rbxassetid://507770818", -- laugh: a short shrug and bob while they speak
	wave = "rbxassetid://507770239",
	land = "rbxassetid://507767968", -- the fall pose, for dropping in
}
local LOAD_TIMEOUT = 8 -- seconds before giving up on the 3D avatar
local FIELD_OF_VIEW = 30 -- a long lens flattens the face less

export type View = {
	frame: Frame,
	viewport: ViewportFrame?,
	full: boolean,
	pending: string?,
	span: { top: number, bottom: number }?,
	headshot: ImageLabel,
	rig: Model?,
	tracks: { [string]: AnimationTrack },
	active: boolean,
	ready: boolean,
	destroyed: boolean,
	play: (self: View, name: string) -> (),
	setActive: (self: View, on: boolean) -> (),
	destroy: (self: View) -> (),
}

local function headshot(parent: Frame, userId: number, span: { top: number, bottom: number }?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Headshot"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	if span then
		-- A spanned view is much bigger than the avatar inside it (the tutorial's reaches past the screen's
		-- edges), so a picture filling it drew a giant head until the 3D avatar loaded. Put the bust where
		-- the avatar's head and shoulders will stand instead.
		local tall = (span.bottom - span.top) * 0.45
		image.AnchorPoint = Vector2.new(0.5, 0)
		image.Position = UDim2.fromScale(0.5, span.top)
		image.Size = UDim2.fromScale(1, tall)
		local square = Instance.new("UIAspectRatioConstraint")
		square.AspectRatio = 1
		square.DominantAxis = Enum.DominantAxis.Height
		square.Parent = image
	end
	image.ZIndex = parent.ZIndex + 1
	image.Parent = parent
	task.spawn(function()
		local ok, content = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size420x420)
		if ok and image.Parent then
			image.Image = content
		end
	end)
	return image
end

-- Phones with little memory, or players who turned the graphics all the way down, get the picture.
local function lowEnd(): boolean
	local ok, quality = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel
	end)
	local lowest = ok and quality == Enum.SavedQualitySetting.QualityLevel1
	return lowest or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and ok and quality ~= Enum.SavedQualitySetting.Automatic and quality.Value <= 2)
end

-- Builds the rig. Yields; returns nil on any failure.
local function buildRig(userId: number): Model?
	local ok, rig = pcall(function()
		local description = Players:GetHumanoidDescriptionFromUserId(userId)
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not rig then
		return nil
	end
	local model = rig :: Model
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = item.Name == "HumanoidRootPart"
			item.CanCollide = false
			item.CastShadow = false
		elseif item:IsA("Script") or item:IsA("LocalScript") then
			item:Destroy() -- no Animate or Health scripts: this rig only does what we tell it
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	return model
end

-- Points the camera at the avatar, from the waist up or (full) head to toe.
local function frameShot(camera: Camera, rig: Model, full: boolean, span: { top: number, bottom: number }?)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = rig:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return
	end
	-- Waist (the root) to the top of the head, plus a little room. Not the bounding box: wings, capes
	-- and other accessories can make that several times taller than the body.
	local top = head.Position.Y + head.Size.Y / 2
	local feet = root.Position.Y - (top - root.Position.Y) * 1.15 -- about where the feet are
	for _, name in { "LeftFoot", "RightFoot" } do
		local foot = rig:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			feet = math.min(feet, foot.Position.Y - foot.Size.Y / 2)
		end
	end
	if span then
		-- The head's top at span.top and the soles at span.bottom, as shares of the view's height
		-- from the top. The view is see-through, so arms and accessories may reach anywhere in it.
		local seen = (top - feet) / (span.bottom - span.top)
		local middle = top - (0.5 - span.top) * seen
		local at = Vector3.new(root.Position.X, middle, root.Position.Z)
		local away = (seen / 2) / math.tan(math.rad(FIELD_OF_VIEW / 2))
		camera.FieldOfView = FIELD_OF_VIEW
		camera.CFrame = CFrame.lookAt(at + root.CFrame.LookVector * away + root.CFrame.RightVector * away * 0.18, at)
		return
	end
	local bottom = if full then feet else root.Position.Y - (top - root.Position.Y) * 0.35
	local height = (top - bottom) * 1.12
	local target = Vector3.new(root.Position.X, (top + bottom) / 2, root.Position.Z)
	local distance = (height / 2) / math.tan(math.rad(FIELD_OF_VIEW / 2))
	-- A little off to the side, so the avatar turns slightly toward the middle of the screen.
	local from = target + (root.CFrame.LookVector * distance) + (root.CFrame.RightVector * distance * 0.18)
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(from, target)
end

function PlayerAvatarView.new(frame: Frame, options: { userId: number?, full: boolean?, span: { top: number, bottom: number }? }?): View
	local player = Players.LocalPlayer
	local id = options and options.userId or player.UserId
	local self = setmetatable({
		frame = frame,
		viewport = nil,
		headshot = headshot(frame, id, options and options.span),
		rig = nil,
		tracks = {},
		active = true,
		ready = false,
		destroyed = false,
		full = options ~= nil and options.full == true,
		span = options and options.span,
	}, PlayerAvatarView) :: any

	if lowEnd() then
		return self
	end

	task.spawn(function()
		local done, gaveUp, rig = false, false, nil
		task.spawn(function()
			rig = buildRig(id)
			done = true
			if gaveUp and rig then
				rig:Destroy() -- it came too late: the headshot is already showing
			end
		end)
		local started = os.clock()
		while not done and os.clock() - started < LOAD_TIMEOUT do
			task.wait(0.1)
		end
		gaveUp = not done
		if not rig or self.destroyed then
			if rig then
				rig:Destroy()
			end
			return -- the headshot stays
		end

		-- No rounded corners: a ViewportFrame ignores them, so give it a plain area to stand in.
		local viewport = Instance.new("ViewportFrame")
		viewport.Name = "Avatar"
		viewport.BackgroundTransparency = 1
		viewport.Size = UDim2.fromScale(1, 1)
		viewport.ZIndex = frame.ZIndex + 2
		viewport.Ambient = Color3.fromRGB(205, 198, 215)
		viewport.LightColor = Color3.fromRGB(255, 248, 235)
		viewport.LightDirection = Vector3.new(-1, -1.2, -1.4)
		local world = Instance.new("WorldModel") -- lets the Animator move the rig inside the viewport
		world.Parent = viewport
		rig.Parent = world
		rig:PivotTo(CFrame.new(0, 0, 0))
		local camera = Instance.new("Camera")
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		frameShot(camera, rig, self.full, self.span)
		-- In the game before loading animations: an Animator outside the DataModel loads empty tracks.
		viewport.Visible = false
		viewport.Parent = frame

		local humanoid = rig:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid))
		if animator then
			for name, asset in ANIMATIONS do
				local animation = Instance.new("Animation")
				animation.AnimationId = asset
				local ok, track = pcall(animator.LoadAnimation, animator, animation)
				if ok and track then
					track.Looped = name == "idle"
					track.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
					self.tracks[name] = track
				end
			end
		end

		viewport.Visible = self.active
		self.viewport, self.rig, self.ready = viewport, rig, true
		self.headshot.Visible = false
		if self.active and self.tracks.idle then
			self.tracks.idle:Play(0)
		end
		if self.pending then
			self:play(self.pending)
			self.pending = nil
		end
	end)
	return self
end

-- Plays a one-off gesture over the idle. Does nothing until the avatar has loaded.
function PlayerAvatarView.play(self: View, name: string)
	if not self.ready then
		self.pending = name -- played as soon as the avatar has loaded
		return
	end
	local track = self.tracks[name]
	if not self.active or not track then
		return
	end
	if name == "idle" then
		track:Play(0.2)
		return
	end
	for other, playing in self.tracks do
		if other ~= "idle" and playing.IsPlaying then
			playing:Stop(0.15)
		end
	end
	track:Play(0.15)
end

-- Stops every animation while the frame is off screen, and starts the idle again when it comes back.
function PlayerAvatarView.setActive(self: View, on: boolean)
	if self.active == on then
		return
	end
	self.active = on
	if self.viewport then
		self.viewport.Visible = on
	end
	for _, track in self.tracks do
		if not on and track.IsPlaying then
			track:Stop(0)
		end
	end
	if on and self.ready and self.tracks.idle then
		self.tracks.idle:Play(0.2)
	end
end

function PlayerAvatarView.destroy(self: View)
	self.destroyed = true
	for _, track in self.tracks do
		track:Stop(0)
		track:Destroy()
	end
	self.tracks = {}
	if self.viewport then
		self.viewport:Destroy()
	end
	self.headshot:Destroy()
end

return PlayerAvatarView
