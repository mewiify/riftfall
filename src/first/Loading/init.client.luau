-- The loading screen, from Roblox's join screen to the hub. Parts.luau holds the animation, Show.luau the
-- running order, Stage.luau the drawing. This script loads pictures, follows the real loading progress and
-- tells the rest of the game where it is through attributes on the player (they stay on this device):
--
--   Loading   "on" while the screen is up, "home" while the hub slides in, gone when it has finished.
--             The guided first battle waits for this (HubUI.client.luau), so the tutorial never starts early.
--   HubReady  set by HubUI once the hub is drawn: "new" or "back" (has played before, gets a shorter version).
--
-- With any picture ID missing in Art.luau this script does nothing and the game opens as it did before.

local Art = require(script:WaitForChild("Art"))
if not Art.ready() then
	return
end

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")

-- These heroes' pictures come with the game (<Hero>1 and <Hero>2 here), not from an uploaded image.
local EMBEDDED = { Stoker = true, Brawler = true, Herbalist = true, Drummer = true, Baker = true, Tracker = true, Sniper = true }

local player = Players.LocalPlayer
player:SetAttribute("Loading", "on")

local gui, link, presses
local finished = false
local function finish()
	if finished then
		return
	end
	finished = true
	if link then
		link:Disconnect()
	end
	if presses then
		presses:Disconnect()
	end
	if gui then
		gui:Destroy()
	end
	player:SetAttribute("Loading", nil) -- last, whatever happened: the game waits for this
end

local FIRST_PICTURES = 25 -- seconds to wait for the opening pictures before giving up on the show
local SETTLE = 6 -- seconds the star waits at most for the game's own start-up work to stop eating frames
local GIVE_UP = 60 -- seconds after which a stuck load no longer holds the title back

local function run()
	local Heroes = require(script:WaitForChild("Heroes"))
	local Show = require(script:WaitForChild("Show"))
	script:WaitForChild("Light")
	local Stage = require(script:WaitForChild("Stage"))
	local playerGui = player:WaitForChild("PlayerGui")

	gui = Instance.new("ScreenGui")
	gui.Name = "RiftfallLoading"
	gui.DisplayOrder = 1000
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	local shield = Instance.new("TextButton") -- keeps taps off the hub underneath
	shield.Name = "Shield"
	shield.Text = ""
	shield.BackgroundTransparency = 1
	shield.AutoButtonColor = false
	shield.Selectable = false
	shield.Size = UDim2.fromScale(1, 1)
	shield.ZIndex = 0
	shield.Parent = gui

	local here = {}
	local random = Random.new()
	local show = Show.new(#Heroes, random, function(i)
		return here[Heroes[i].id] == true
	end)
	local calm = GuiService.ReducedMotionEnabled
	show.calm = calm
	-- An idle player who was moved here mid-farm (server/Rejoin) isn't at the screen to tap, and the farming only
	-- starts again once the hub opens.
	local sent = TeleportService:GetLocalPlayerTeleportData()
	show.noTap = type(sent) == "table" and type(sent.farm) == "table"
	local stage = Stage.new(gui)
	stage.calm = calm
	stage:draw(show, 0)
	ReplicatedFirst:RemoveDefaultLoadingScreen()

	-- Pictures: what the opening needs, then the fall, with the heroes arriving in a random order meanwhile.
	-- Roblox must be given image objects: handed bare IDs, it reports pictures that loaded fine as failed.
	local function load(names, from, done)
		local list, nameOf = {}, {}
		for _, name in ipairs(names) do
			if from[name] ~= 0 then
				local uri = Art.uri(from[name])
				local image = Instance.new("ImageLabel")
				image.Image = uri
				nameOf[string.match(uri, "%d+$")] = name
				table.insert(list, image)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list, function(uri, status)
				local name = nameOf[string.match(tostring(uri), "%d+$")]
				if name then
					done(name, status == Enum.AssetFetchStatus.Success, status)
				end
			end)
		end)
		for _, image in ipairs(list) do
			image:Destroy()
		end
	end
	local opening, rest, isFirst = Art.First, {}, {}
	for _, name in ipairs(opening) do
		isFirst[name] = true
	end
	for name in pairs(Art.Scene) do
		if not isFirst[name] then
			table.insert(rest, name)
		end
	end
	local openingDone, restDone, restFinished = false, 0, false
	local began = os.clock()
	local arrived = {} -- how each opening picture came in, for the warning below
	task.spawn(function()
		load(opening, Art.Scene, function(name, ok, status)
			arrived[name] = { ok = ok, note = string.format("%s after %.1fs", status.Name, os.clock() - began) }
		end)
		openingDone = true
		task.spawn(function()
			load(rest, Art.Scene, function()
				restDone = restDone + 1
			end)
			restFinished = true
		end)
		local order = {}
		for _, hero in ipairs(Heroes) do
			table.insert(order, random:NextInteger(1, #order + 1), hero.id)
		end
		for _, id in ipairs(order) do
			if EMBEDDED[id] then
				here[id] = stage:prepareEmbedded(id)
				continue
			end
			load({ id }, Art.Heroes, function(name, ok)
				here[name] = ok
			end)
		end
	end)

	-- The hub counts as loaded once it is drawn and its own pictures are here.
	local hubDone = false
	task.spawn(function()
		while not player:GetAttribute("HubReady") do
			player:GetAttributeChangedSignal("HubReady"):Wait()
		end
		task.delay(8, function()
			hubDone = true
		end)
		local hub = playerGui:FindFirstChild("RiftfallHubView")
		if hub then
			pcall(function()
				ContentProvider:PreloadAsync({ hub })
			end)
		end
		hubDone = true
	end)

	while not openingDone and os.clock() - began < FIRST_PICTURES do
		task.wait()
	end
	local missing = {}
	for _, name in ipairs(opening) do
		local picture = arrived[name]
		if not picture then
			table.insert(missing, name .. " (nothing yet)")
		elseif not picture.ok then
			table.insert(missing, name .. " (" .. picture.note .. ")")
		end
	end
	if #missing > 0 then -- slow or blocked: keep the plain join screen until the hub is there
		warn(string.format("After %.1fs the loading screen is still missing pictures, so the hub opens without it: %s", os.clock() - began, table.concat(missing, ", ")))
		while not hubDone and os.clock() - began < GIVE_UP do
			task.wait()
		end
		return
	end

	-- The game builds a lot in its first seconds. Starting in the middle of that plays in slow motion.
	local settling, smooth = os.clock(), 0
	while smooth < 5 and os.clock() - settling < SETTLE do
		smooth = RunService.RenderStepped:Wait() < 1 / 15 and smooth + 1 or 0
	end

	show.onPart = function(part)
		if part == "fall" then
			local hub = playerGui:FindFirstChild("RiftfallHubView")
			local field = hub and hub.Enabled and hub:FindFirstChild("CampaignField", true)
			if field then
				stage:landOn(field)
			end
		end
		if part ~= "home" then
			return
		end
		-- Land on the star in the hub's own logo, wherever this screen size puts it.
		local hub = playerGui:FindFirstChild("RiftfallHubView")
		local star = hub and hub.Enabled and hub:FindFirstChild("LogoStar", true)
		if star then
			local x, y = stage:toCanvas(star.AbsolutePosition + star.AbsoluteSize / 2)
			show.target = { x = x, y = y, s = star.AbsoluteSize.X / stage.scale.Scale / 640 }
		end
		player:SetAttribute("Loading", "home")
	end

	local function tapped()
		show:tap()
	end
	shield.Activated:Connect(tapped)
	presses = UserInputService.InputBegan:Connect(function(input, used)
		local kind = input.UserInputType
		if not used and (kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.Gamepad1) then
			tapped()
		end
	end)

	if calm then
		show:enter("hold")
	end
	local shownProgress = 0
	local over = false
	link = RunService.RenderStepped:Connect(function(dt)
		if over then
			return
		end
		local ok, err = pcall(function()
			dt = math.min(dt, 1 / 12) -- a slow frame delays the motion instead of skipping it
			local real = 0.35 * (game:IsLoaded() and 1 or 0) + 0.45 * (restFinished and 1 or restDone / #rest) + 0.2 * (hubDone and 1 or 0)
			show.loaded = (game:IsLoaded() and restFinished and hubDone) or os.clock() - began > GIVE_UP
			shownProgress = show.loaded and 1 or shownProgress + (math.max(real, shownProgress) - shownProgress) * math.min(1, dt * 6)
			show.progress = shownProgress
			show.quick = player:GetAttribute("HubReady") == "back"
			show:step(dt)
			if not show.done then
				stage:draw(show, dt)
			end
		end)
		if not ok then
			warn("The loading screen stopped early", err)
		end
		over = not ok or show.done
	end)
	while not over do
		task.wait()
	end
end

local ok, err = pcall(run)
if not ok then
	warn("The loading screen stopped early", err)
end
finish()
