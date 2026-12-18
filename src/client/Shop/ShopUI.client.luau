--!strict
-- The shop window: Rift Pass, cosmetics, gems and the free first-season track.
-- The hub header and standalone battle shortcut share the same shop window.
-- Every purchase is checked by the server (ShopService). Robux items show Roblox's own prompt;
-- items not set up on Roblox yet can be test-bought in Studio only.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local shopRequest = ReplicatedStorage:WaitForChild("RiftfallRemotes"):WaitForChild("ShopRequest") :: RemoteFunction

local make, corner, label, button = UIKit.make, UIKit.corner, UIKit.label, UIKit.button
local COLORS = UIKit.COLORS

local gui = make("ScreenGui", {
	Name = "RiftfallShop",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 13, -- above the hub (12), below the fight results screen (14)
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local area = UIKit.stage(gui)

local function icon(name: string, props: { [string]: any })
	if UIKit.hasIcon(name) then
		UIKit.icon(name, props).Parent = props.Parent
	end
end

-- Notices go through the battle screen's notice line.
local function toast(text: string)
	local battleGui = playerGui:FindFirstChild("RiftfallGui")
	if battleGui then
		battleGui:SetAttribute("Toast", text)
	end
end

-- Ask the hub to fetch fresh data, so the gem count on screen updates.
local function refreshHub()
	local hub = playerGui:FindFirstChild("RiftfallHub")
	local control = hub and hub:FindFirstChild("DevControl")
	if control and control:IsA("BindableFunction") then
		task.spawn(function()
			pcall(function()
				control:Invoke("get")
			end)
		end)
	end
end

-- Window --------------------------------------------------------------------------------

-- In battle, keep Shop next to Units. The hub has its own header shortcut.
-- It lives in the same screen layer as that button, so it scales and hides with it.
local openButton = button({
	Size = UDim2.fromOffset(100, 50),
	Text = "Shop",
	Icon = if UIKit.hasIcon("Shop") then "Shop" else nil,
	IconSide = "Left",
	BackgroundColor3 = COLORS.panel,
	Visible = false,
})
openButton.Name = "OpenShop"
UIKit.trim(openButton, COLORS.active, 0.24)

local function unitsButton(): (GuiObject?, LayerCollector?)
	local styled = playerGui:FindFirstChild("RiftfallHubView")
	if styled and styled:IsA("ScreenGui") and styled.Enabled then
		return nil, nil
	end
	local battle = playerGui:FindFirstChild("RiftfallGui")
	local nav = battle and battle:FindFirstChild("NavUnits", true)
	if battle and nav and nav:IsA("GuiObject") and nav.Visible and (nav.Parent :: GuiObject).Visible then
		return nav, battle :: LayerCollector
	end
	return nil, nil
end

local shade = make("TextButton", {
	Name = "Shade", BackgroundColor3 = COLORS.bg, BackgroundTransparency = 0.25,
	Size = UDim2.fromScale(1,1), Text = "", BorderSizePixel = 0, AutoButtonColor = false, Visible = false, ZIndex = 4,
})
shade.Parent = gui
area.ZIndex = 5
local window = make("Frame", {
	Name = "ShopWindow", AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.52),
	Size = UDim2.fromScale(0.74,0.82), Active = true, Visible = false, ZIndex = 5,
}, { corner(0.025) })
window.Parent = area
UIKit.panel(window)
UIKit.heading(window,"Shop","Shop",0.128)

local function blocked(): boolean
	local battleGui = playerGui:FindFirstChild("RiftfallGui")
	local results = playerGui:FindFirstChild("RiftfallResults")
	return (battleGui ~= nil and (battleGui:GetAttribute("Tutorial") == true or battleGui:GetAttribute("Center") == "card"))
		or (results ~= nil and results:IsA("ScreenGui") and results.Enabled)
end

window:GetPropertyChangedSignal("Visible"):Connect(function()
	shade.Visible = window.Visible
	if window.Visible then openButton.Visible = false end
end)
shade.Activated:Connect(function() window.Visible = false end)

local balance = make("Frame", {Position=UDim2.fromScale(0.54,0.026), Size=UDim2.fromScale(0.26,0.077), BackgroundColor3=COLORS.bg, ZIndex=7}, {corner(0.5)})
balance.Parent = window
UIKit.trim(balance)
icon("Gems",{Parent=balance,Position=UDim2.fromScale(0.045,0.1),Size=UDim2.fromScale(0.2,0.8),ZIndex=8})
local gemsLabel = label({Position=UDim2.fromScale(0.25,0.1),Size=UDim2.fromScale(0.69,0.8),Text="",MaxText=22,Outline=false,ZIndex=8})
gemsLabel.Parent = balance
local closeButton = button({Name="Close",Position=UDim2.fromScale(0.824,0.023),Size=UDim2.fromScale(0.15,0.082),Text="Close",Icon="Back",IconSide="Left",MaxText=20,ZIndex=7})
closeButton.Parent = window

local PAGES = { "Pass", "Looks", "Track", "Gems" } -- looks first, gems last (blueprint: honest browsing)
local page = "Pass"
local tabs: { [string]: TextButton } = {}
for i, name in PAGES do
	local tab = button({
		Position = UDim2.fromScale(0.027 + (i - 1) * 0.24, 0.153),
		Size = UDim2.fromScale(0.226, 0.084),
		Name = name, Text = if name == "Track" then "Free Track" elseif name == "Pass" then "Rift Pass" else name,
		Icon = ({"SeasonPass","Skins","Events","Gems"})[i], IconSide = "Left", MaxText = 21,
		ZIndex = 6,
	})
	tab.Parent = window
	tabs[name] = tab
end

local body = make("ScrollingFrame", {
	Name = "Items",
	Position = UDim2.fromScale(0.027, 0.266),
	Size = UDim2.fromScale(0.952, 0.703),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = COLORS.active, ScrollingDirection = Enum.ScrollingDirection.Y,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 6,
})
make("UIPadding",{PaddingLeft=UDim.new(0,2),PaddingTop=UDim.new(0,2),PaddingBottom=UDim.new(0,4)}).Parent=body
body.Parent = window

-- Talking to the server -----------------------------------------------------------------

local view: { [string]: any }? = nil
local busy = false
local draw: () -> ()

local function request(action: string, arg: any?): { [string]: any }?
	if busy then
		return nil
	end
	busy = true
	local ok, res = pcall(function()
		return shopRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok or typeof(res) ~= "table" then
		toast("Couldn't reach the shop")
		return nil
	end
	if res.view then
		view = res.view
	end
	if res.message then
		toast(res.message)
	end
	if res.ok and action ~= "get" and action ~= "equip" then
		refreshHub()
	end
	draw()
	return res
end

-- Robux items: Roblox's own prompt when the product exists, a free pretend buy in Studio otherwise.
local function buyWithRobux(itemId: string, productId: number, isPass: boolean)
	if productId ~= 0 then
		if isPass then
			MarketplaceService:PromptGamePassPurchase(player, productId)
		else
			MarketplaceService:PromptProductPurchase(player, productId)
		end
	elseif view and view.studio then
		request("testBuy", itemId)
	else
		toast("Not on sale yet")
	end
end
MarketplaceService.PromptProductPurchaseFinished:Connect(function(_userId, _productId, bought)
	if bought then
		task.wait(1) -- give the server a moment to pay out the receipt
		request("get")
		refreshHub()
	end
end)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(_player, _passId, bought)
	if bought then
		task.wait(1)
		request("get")
	end
end)

-- Pages ------------------------------------------------------------------------------------

local function row(order: number, height: number, key: string?): Frame
	local f = make("Frame", {
		Size = UDim2.new(1, -10, 0, math.max(43, math.round(height * math.clamp(area.AbsoluteSize.Y/850, 0.68, 2)))),
		BackgroundColor3 = COLORS.inset,
		LayoutOrder = order,
		ZIndex = 7,
	}, { corner(0.12) })
	UIKit.trim(f, COLORS.muted, 0.8)
	if key then
		icon(key,{Parent=f,Position=UDim2.fromScale(0.013,0.1),Size=UDim2.fromScale(0.083,0.8),ZIndex=8})
		f:SetAttribute("WithIcon",true)
	end
	f.Parent = body
	return f
end

local function price(text: string, color: Color3, enabled: boolean, onTap: () -> ()): TextButton
	local b = button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.985, 0.5),
		Size = UDim2.fromScale(0.2, 0.7),
		Text = text,
		BackgroundColor3 = if not enabled then COLORS.cooling elseif color == COLORS.green then COLORS.yellow else color,
		MaxText = 21,
		AutoButtonColor = enabled,
		ZIndex = 8,
	})
	if enabled then
		b.Activated:Connect(onTap)
	end
	return b
end

local function title(parent: Instance, text: string, sub: string?)
	local x = if parent:GetAttribute("WithIcon") then 0.11 else 0.025
	local span = if parent:GetAttribute("Wide") then 0.97-x else 0.76-x
	label({ Position = UDim2.fromScale(x, if sub then 0.09 else 0.1), Size = UDim2.fromScale(span, if sub then 0.4 else 0.8),
		Text = text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = if sub then 24 else 19, ZIndex = 8, Outline = false,
		TextColor3 = if sub then COLORS.active else COLORS.text }).Parent = parent
	if sub then
		label({ Position = UDim2.fromScale(x, 0.51), Size = UDim2.fromScale(span, 0.405), Text = sub, TextWrapped = true,
			TextColor3 = COLORS.muted, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, ZIndex = 8, Outline = false }).Parent = parent
	end
end

-- A row of cards that scrolls sideways. It keeps its place when the page is drawn again.
local CARD_WIDTH, CARD_GAP = 170, 10
local slid: { [string]: number } = {}
local function strip(name: string, order: number, startAt: number): ScrollingFrame
	local step = UIKit.px(CARD_WIDTH + CARD_GAP)
	local s = make("ScrollingFrame", {
		Name = name,
		Size = UDim2.new(1, -10, 0, UIKit.px(250)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollingDirection = Enum.ScrollingDirection.X,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		ZIndex = 7,
	}, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, UIKit.px(CARD_GAP)), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
	})
	s.Parent = body
	task.defer(function() -- the canvas has its width only after the cards are in
		s.CanvasPosition = Vector2.new(slid[name] or math.max(0, startAt - 2) * step, 0)
		s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			slid[name] = s.CanvasPosition.X
		end)
	end)
	return s
end
local function card(parent: Instance, order: number, color: Color3): Frame
	local f = make("Frame", {
		Size = UDim2.new(0, UIKit.px(CARD_WIDTH), 1, -20),
		BackgroundColor3 = color,
		LayoutOrder = order,
		ZIndex = 7,
	}, { corner(0.08), UIKit.outline(2.5) })
	f.Parent = parent
	return f
end

-- Perks that are sold in the list but not working yet.
local SOON = { ["Extra saved teams"] = true }

local function drawPass(v: { [string]: any })
	local pass = Shop.Pass
	local head = row(1, 105, "SeasonPass")
	head.BackgroundColor3 = Color3.fromHex("33345C")
	UIKit.trim(head, COLORS.active, 0.32)
	UIKit.shade(0.62).Parent = head
	title(head, pass.name, "Pay once. Auto battle and 2x speed stay free.")
	price(if v.pass then "Owned" else string.format("%d Robux", pass.robux), COLORS.green, not v.pass, function()
		buyWithRobux(pass.id, pass.gamePassId, true)
	end).Parent = head
	local perks = strip("Perks", 2, 1)
	local perkIcons = { "Speed", "AutoNext", "EditTeam", "VIP", "ProfileFrames", "Gold" }
	for i, perk in pass.perks do
		local c = card(perks, i, COLORS.inset)
		local key = perkIcons[i]
		local hasIcon = key ~= nil and UIKit.hasIcon(key)
		if hasIcon then
			icon(key, { Parent = c, Position = UDim2.fromScale(0.26, 0.04), Size = UDim2.fromScale(0.48, 0.28), ZIndex = 8 })
		end
		label({ Position = UDim2.fromScale(0.08, if hasIcon then 0.34 else 0.08), Size = UDim2.fromScale(0.84, if hasIcon then 0.39 else 0.66), Text = perk, MaxText = 22, ZIndex = 8 }).Parent = c
		if SOON[perk] then
			label({ Position = UDim2.fromScale(0.08, 0.78), Size = UDim2.fromScale(0.84, 0.14), Text = "Coming soon", TextColor3 = COLORS.muted, MaxText = 16, ZIndex = 8, Outline = false }).Parent = c
		end
	end
	if v.pass then
		local r = row(20, 78, "AutoNext")
		local on = player:GetAttribute("AutoNext") == true
		title(r, "Auto-next", "After a new campaign win, start the next stage by itself.")
		price(if on then "ON" else "OFF", if on then COLORS.green else COLORS.panelLight, true, function()
			player:SetAttribute("AutoNext", not on)
			draw()
		end).Parent = r
	end
	-- Gold boosts (Earl, 2026-12-18). Bonuses add up; gold never goes past 4x.
	local booster = Shop.GoldBooster
	local b = row(30, 90, "Gold")
	title(b, booster.name, "2x gold from battles and AFK, forever. Adds to the Rift Pass bonus.")
	price(if v.goldBooster then "Owned" else string.format("%d Robux", booster.robux), COLORS.green, not v.goldBooster, function()
		buyWithRobux(booster.id, booster.gamePassId, true)
	end).Parent = b
	local timed = Shop.GoldBoost24h
	local left = math.max(0, (v.goldBoostUntil or 0) - (v.now or 0))
	local t = row(31, 90, "Gold")
	title(t, timed.name, if left > 0
		then string.format("Active: %dh %dm left. Buying again adds 24 hours.", left // 3600, (left % 3600) // 60)
		else "2x gold from battles and AFK for a day. Can be bought again.")
	price(string.format("%d Robux", timed.robux), COLORS.green, true, function()
		buyWithRobux(timed.id, timed.productId, false)
	end).Parent = t
end

local KIND_NAMES = { frame = "Card frame", name = "Name color", effect = "Effect color", outfit = "Hero outfit" }

local function drawLooks(v: { [string]: any })
	for i, c in Shop.Cosmetics do
		local state = v.cosmetics[c.id] or {}
		local r = row(i, 70)
		local swatch = make("Frame", {
			Position = UDim2.fromScale(0.01, 0.15),
			Size = UDim2.fromScale(0.05, 0.7),
			BackgroundColor3 = c.color,
			ZIndex = 8,
		}, { corner(0.3), UIKit.outline(2), make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		swatch.Parent = r
		local where = if c.source == "pass" then "Comes with the Rift Pass"
			elseif c.source == "track" then "Free track reward"
			elseif c.source == "grant" then "Private test reward"
			else KIND_NAMES[c.kind] .. (if c.effect then " for " .. c.effect else "")
		local holder = make("Frame", { Position = UDim2.fromScale(0.06, 0), Size = UDim2.fromScale(0.94, 1), BackgroundTransparency = 1, ZIndex = 8 })
		holder.Parent = r
		title(holder, c.name, where .. (if c.ready then "" else "  ·  coming soon"))
		if state.owned then
			price(if state.equipped then "Equipped" else "Equip", if state.equipped then COLORS.blue else COLORS.purple, true, function()
				request("equip", c.id)
			end).Parent = r
		elseif c.source == "shop" and c.gems then
			price(string.format("%d gems", c.gems), COLORS.purple, c.ready, function()
				request("buyCosmetic", c.id)
			end).Parent = r
		elseif c.source == "shop" and c.robux then
			price(string.format("%d Robux", c.robux), COLORS.green, c.ready, function()
				buyWithRobux(c.id, c.productId or 0, false)
			end).Parent = r
		end
	end
end

local function rewardText(tier: number): string
	local r = Shop.trackReward(tier)
	local parts = {}
	if r.gems > 0 then table.insert(parts, r.gems .. " gems") end
	if r.gold > 0 then table.insert(parts, r.gold .. " gold") end
	if r.cores > 0 then table.insert(parts, r.cores .. (if r.cores == 1 then " Rift Core" else " Rift Cores")) end
	if r.cosmetic then
		local c = Shop.cosmetic(r.cosmetic)
		table.insert(parts, if c then c.name else r.cosmetic)
	end
	return table.concat(parts, "\n")
end

local function drawTrack(v: { [string]: any })
	local track = Shop.Track
	local head = row(0, 96, "XP")
	local inTier = v.trackPoints % track.pointsPerTier
	title(head, string.format("%s  ·  tier %d of %d", track.name, v.trackTier, track.tiers),
		if v.trackTier >= track.tiers then "Track complete" else string.format("%d / %d XP to the next tier. Earn XP in any mode.", inTier, track.pointsPerTier))
	local claimable = v.trackTier > v.trackClaimed
	price(if claimable then "Claim" elseif v.trackClaimed > 0 then "Claimed" else "Keep playing", COLORS.green, claimable, function()
		request("claimTrack")
	end).Parent = head
	local tiers = strip("Tiers", 1, v.trackClaimed + 1)
	for tier = 1, track.tiers do
		local done = tier <= v.trackClaimed
		local reached = tier <= v.trackTier
		local c = card(tiers, tier, if done then COLORS.panel elseif reached then Color3.fromHex("19505A") else COLORS.inset)
		label({ Position = UDim2.fromScale(0.08, 0.05), Size = UDim2.fromScale(0.84, 0.17), Text = "Tier " .. tier, TextColor3 = if reached then COLORS.active else COLORS.muted, MaxText = 22, ZIndex = 8 }).Parent = c
		label({ Position = UDim2.fromScale(0.08, 0.25), Size = UDim2.fromScale(0.84, 0.52), Text = rewardText(tier), MaxText = 20, ZIndex = 8 }).Parent = c
		if reached then
			label({ Position = UDim2.fromScale(0.08, 0.8), Size = UDim2.fromScale(0.84, 0.15), Text = if done then "✓ Claimed" else "Ready", TextColor3 = if done then COLORS.hp else COLORS.active, MaxText = 18, ZIndex = 8 }).Parent = c
		end
	end
end

local function drawGems(v: { [string]: any })
	if v.gemsRestricted then
		local r = row(1, 90)
		title(r, "Gem packs aren't available here", "You can still earn gems from stages, the Tower, bosses and the free track.")
		return
	end
	local note = row(0, 73, "Info")
	note:SetAttribute("Wide",true)
	title(note, "Gems buy summons and looks. Summon odds are shown on the Summon page before you spend.")
	for i, pack in Shop.Packs do
		local r = row(i, 79, "GemPack")
		title(r, pack.name, string.format("%d gems", pack.gems))
		price(string.format("%d Robux", pack.robux), COLORS.green, true, function()
			buyWithRobux(pack.id, pack.productId, false)
		end).Parent = r
	end
end

function draw()
	for name, tab in tabs do
		UIKit.tab(tab, name == page)
	end
	for _, child in body:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if not body:FindFirstChildOfClass("UIListLayout") then
		make("UIListLayout", { Padding = UDim.new(0, UIKit.px(8)), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = body
		-- Room for the rows' outlines, which the scrolling list would otherwise cut off at the edges.
		make("UIPadding", { PaddingTop = UDim.new(0, UIKit.px(6)), PaddingLeft = UDim.new(0, UIKit.px(6)), PaddingBottom = UDim.new(0, UIKit.px(6)) }).Parent = body
	end
	local v = view
	if not v then
		return
	end
	gemsLabel.Text = string.format("%d gems", v.gems)
	if page == "Pass" then
		drawPass(v)
	elseif page == "Looks" then
		drawLooks(v)
	elseif page == "Track" then
		drawTrack(v)
	else
		drawGems(v)
	end
end

local function fit()
	local small = area.AbsoluteSize.Y < 600
	window.Size = if small then UDim2.fromScale(0.86,0.87) else UDim2.fromScale(0.72,0.82)
	if window.Visible then draw() end
end
area:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
for name, tab in tabs do
	tab.Activated:Connect(function()
		page = name
		body.CanvasPosition = Vector2.zero
		draw()
	end)
end
local function openShop()
	if blocked() or window.Visible then return end
	window.Visible = true
	request("get")
end
openButton.Activated:Connect(openShop)
local shortcut = Instance.new("BindableEvent")
shortcut.Name = "OpenFromHub"
shortcut.Event:Connect(openShop)
shortcut.Parent = gui
closeButton.Activated:Connect(function()
	window.Visible = false
end)

-- Keep the button next to Units. Hidden during the guided first battle and while a fight's results show.
local function follow()
	local target, layer = unitsButton()
	if not target or not layer or window.Visible or blocked() then
		openButton.Visible = false
		if blocked() then
			window.Visible = false
		end
		return
	end
	if openButton.Parent ~= layer then
		openButton.Parent = layer
	end
	local at = target.AbsolutePosition - layer.AbsolutePosition
	local size = target.AbsoluteSize
	local h = math.max(28, math.floor(size.Y * 0.42))
	local w = math.floor(size.X) -- never wider than the Units column, so it covers nothing beside it
	local gap = 6
	local below = at.Y + size.Y + gap + h <= layer.AbsoluteSize.Y
	local x, y = at.X, if below then at.Y + size.Y + gap else at.Y - gap - h
	-- Step right of the dev panel's tab (Studio and the owner only) when the two would touch.
	local devGui = playerGui:FindFirstChild("DevGui")
	local devTab = devGui and devGui:FindFirstChild("Open", true)
	if devTab and devTab:IsA("GuiObject") and devTab.Visible then
		local d0 = devTab.AbsolutePosition - layer.AbsolutePosition
		local d1 = d0 + devTab.AbsoluteSize
		if x < d1.X + gap and x + w > d0.X and y < d1.Y + gap and y + h > d0.Y - gap then
			-- Stay inside the Units column so nothing to the right (like Edit party) gets covered:
			-- narrow the button, or drop it below the tab when it would get too narrow.
			local right = at.X + size.X
			local left = d1.X + gap
			if right - left >= math.max(60, size.X * 0.6) then
				w = right - left
				x = left
			elseif below then
				y = d1.Y + gap
			end
		end
	end
	openButton.Size = UDim2.fromOffset(w, h)
	openButton.Position = UDim2.fromOffset(x, y)
	openButton.ZIndex = 20
	openButton.Visible = true
end
task.spawn(function()
	while true do
		pcall(follow)
		task.wait(0.2)
	end
end)

gui.Parent = playerGui
