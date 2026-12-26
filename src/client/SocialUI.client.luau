--!strict
-- The friends and guilds window (design approved by Earl 2026-12-17). It opens from the hub's
-- Social button (HubView fires PlayerGui.OpenSocial) and has four tabs: Friends, Guild, Chat, Shop.
-- The server (SocialServer.luau) checks everything; this script only draws and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RobloxSocial = game:GetService("SocialService")

local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local socialRequest = remotes:WaitForChild("SocialRequest") :: RemoteFunction
local socialEvent = remotes:WaitForChild("SocialEvent") :: RemoteEvent

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Social = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Social"):WaitForChild("Social"))
local HeroData = require(ReplicatedStorage.Shared:WaitForChild("Combat"):WaitForChild("HeroData"))
local GuildBrowse = require(ReplicatedStorage.Shared:WaitForChild("Social"):WaitForChild("GuildBrowse"))

local COLORS = UIKit.COLORS
local make = UIKit.make
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TABS = { "Friends", "Guild", "Chat", "Shop" }
local tab = "Friends"
local state: any = nil
local profile: any = nil -- a profile card being shown
local guildList: { any }? = nil -- browse or search results
local guildQuery: string? = nil -- the name searched for, or nil for the top guilds
local guildFetchedAt: number? = nil -- os.clock() when guildList came in; nil = fetch again (GuildBrowse.stale)
local guildLoading = false
local guildFailed = false
local chat: { any } = {}
local chatLoaded = false
local chatGuild: string? = nil -- the guild the loaded chat belongs to
local armed: string? = nil -- a button that needs a second tap
local busy = false
local draw: () -> ()

-- Window ----------------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "SocialGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 120,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
})
local stage = UIKit.stage(gui)

local WIDTH, HEIGHT = 780, 560
UIKit.dim(gui, Color3.new(0, 0, 0), 0.45).ZIndex = 0
local window = make("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIDTH, HEIGHT),
	BackgroundColor3 = COLORS.bg,
	BorderSizePixel = 0,
	Active = true,
}, { UIKit.corner(0.03), make("UIStroke", { Color = COLORS.panelLight, Thickness = 3 }) })
UIKit.panel(window)
window.Parent = stage
local scale = make("UIScale", {})
scale.Parent = window

-- The same window everywhere: it takes the big window size (UIKit.WINDOW_BIG), so it shrinks to fit
-- phones and grows on big monitors.
-- It stays below Roblox's top bar, so the menu and chat buttons don't cover the title on phones.
local GuiService = game:GetService("GuiService")
local small = false
local fitted: () -> () = function() end -- moves the parts that differ on phones, once they exist
local function fit()
	local size = stage.AbsoluteSize
	if size.X <= 0 then
		return
	end
	local top = GuiService.TopbarInset.Height
	-- Phones: the window takes the whole screen below the top bar. It gets shorter instead of smaller, and the lists
	-- in it scroll, so text and buttons stay close to their full size.
	small = size.Y < 600 and size.X > size.Y
	if small then
		scale.Scale = math.clamp((size.X - 12) / WIDTH, 0.4, 1.2)
		window.Size = UDim2.fromOffset(WIDTH, (size.Y - top - 8) / scale.Scale)
		window.Position = UDim2.new(0.5, 0, 0.5, top / 2)
		fitted()
		return
	end
	window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	fitted()
	local big = UIKit.WINDOW_BIG
	local fitX = math.min(size.X * big.X.Scale, size.X - 16) / WIDTH
	local fitY = math.min(size.Y * big.Y.Scale, size.Y - 16 - top) / HEIGHT
	scale.Scale = math.clamp(math.min(fitX, fitY), 0.4, 2.2)
	window.Position = UDim2.new(0.5, 0, 0.5, top / 2)
end
stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
fit()

local function corner(pixels: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, pixels) })
end

local function text(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Enum.Font.BuilderSansMedium,
		TextColor3 = COLORS.text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", base)
end

local function button(caption: string, color: Color3?, width: number?): TextButton
	local b = make("TextButton", {
		Size = UDim2.fromOffset(width or 90, 34),
		BackgroundColor3 = color or COLORS.panelLight,
		BorderSizePixel = 0,
		Font = Enum.Font.BuilderSansBold,
		TextColor3 = COLORS.text,
		TextScaled = true,
		Text = caption,
		AutoButtonColor = true,
	}, {corner(7), UIKit.shade(0.82), make("UITextSizeConstraint", {MaxTextSize=16}), make("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)})})
	if color == COLORS.yellow then b.BackgroundColor3=COLORS.active b.TextColor3=COLORS.bg end
	UIKit.trim(b, COLORS.muted, 0.6)
	return b
end

local function box(placeholder: string, width: number, maxLength: number): TextBox
	local b = make("TextBox", {
		Size = UDim2.fromOffset(width, 34),
		BackgroundColor3 = COLORS.inset,
		BorderSizePixel = 0,
		Font = Enum.Font.BuilderSansMedium,
		TextColor3 = COLORS.text,
		PlaceholderColor3 = COLORS.muted,
		PlaceholderText = placeholder,
		TextSize = 15,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { corner(8), make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })
	UIKit.trim(b, COLORS.active, 0.56)
	b:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(b.Text) and (utf8.len(b.Text) :: number) > maxLength then
			b.Text = string.sub(b.Text, 1, utf8.offset(b.Text, maxLength + 1) - 1)
		end
	end)
	return b
end

UIKit.icon("Social",{Position=UDim2.fromOffset(12,9),Size=UDim2.fromOffset(40,38)}).Parent=window
text({Position=UDim2.fromOffset(57,8),Size=UDim2.fromOffset(95,36),Text="Social",FontFace=UIKit.TITLE_FONT,TextColor3=COLORS.active,TextSize=23}).Parent=window

local tabBar = make("Frame", { Position = UDim2.fromOffset(165, 10), Size = UDim2.fromOffset(520, 36), BackgroundTransparency = 1 }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
tabBar.Parent = window
local tabButtons: { [string]: TextButton } = {}
for i, name in TABS do
	local b = button(name, COLORS.panel, 118)
	b.LayoutOrder = i
	b.Parent = tabBar
	tabButtons[name] = b
	b.Activated:Connect(function()
		tab = name
		armed = nil
		profile = nil
		draw()
	end)
end

local body = make("Frame", {
	Name = "Body",
	Position = UDim2.fromOffset(14, 56),
	Size = UDim2.new(1, -28, 1, -104),
	BackgroundColor3 = COLORS.panel,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, { corner(10) })
body.Parent = window

local toast = text({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(1, -40, 0, 30),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = COLORS.active,
	Text = "",
})
toast.Parent = window
-- On phones the list runs to the bottom of the window, and a message shows on top of it for a moment.
UIKit.corner(0.3).Parent = toast
toast.BackgroundColor3 = COLORS.bg
toast.ZIndex = 20
local function showToast(message: string)
	toast.Text = message
	toast.BackgroundTransparency = if small and message ~= "" then 0.08 else 1
end
local toastId = 0
local function say(message: string?)
	if not message then
		return
	end
	toastId += 1
	local mine = toastId
	showToast(message)
	task.delay(4, function()
		if toastId == mine then
			showToast("")
		end
	end)
end

-- Talking to the server -----------------------------------------------------------------------

-- Gold, cores and coins can change: ask the hub to show the new amounts.
local function refreshHub()
	local hub = playerGui:FindFirstChild("RiftfallHub")
	local control = hub and hub:FindFirstChild("DevControl")
	if control and control:IsA("BindableFunction") then
		task.spawn(function()
			pcall(function()
				control:Invoke("refresh")
			end)
		end)
	end
end

local function call(action: string, arg: any?, quiet: boolean?): any
	if busy then
		return nil
	end
	busy = true
	local ok, reply = pcall(function()
		return socialRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok or not reply then
		say("Couldn't reach the server")
		return nil
	end
	if reply.state then
		state = reply.state
	elseif (action == "state" or action == "refresh") and reply.ok then
		-- A refused request ("Still loading", one already running) has no state: keep the last one.
		state = reply.result
	end
	if not quiet or not reply.ok then
		say(reply.message)
	end
	if reply.ok and (action == "claimGifts" or action == "buy") then
		refreshHub()
	end
	return reply
end

-- Drawing helpers ----------------------------------------------------------------------------

-- What is typed or chosen but not sent yet, by field. Updates redraw the page, and must not empty it.
local drafts: { [string]: any } = {}
local waiting = false -- an update came while the player was typing: draw it when they stop

local function keep(b: TextBox, key: string, first: string?)
	b.Text = drafts[key] or first or ""
	b:GetPropertyChangedSignal("Text"):Connect(function()
		drafts[key] = b.Text
	end)
	b.FocusLost:Connect(function()
		task.delay(0.3, function() -- after the button that was tapped, if any
			if waiting then
				draw()
			end
		end)
	end)
end

local function typing(): boolean
	local focused = game:GetService("UserInputService"):GetFocusedTextBox()
	return focused ~= nil and focused:IsDescendantOf(body)
end

local function clear()
	for _, child in body:GetChildren() do
		if not child:IsA("UICorner") then
			child:Destroy()
		end
	end
end

local function scroller(y: number, bottomGap: number?): ScrollingFrame
	local s = make("ScrollingFrame", {
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 1, -(y + (bottomGap or 10))),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = COLORS.panelLight,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingRight = UDim.new(0, 10) }),
	})
	s.Parent = body
	return s
end

local order = 0
local function row(parent: Instance, height: number?): Frame
	order += 1
	local r = make("Frame", {
		Size = UDim2.new(1, 0, 0, height or 46),
		BackgroundColor3 = COLORS.inset,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, { corner(8) })
	r.Parent = parent
	return r
end

local function heading(parent: Instance, caption: string)
	order += 1
	local h = text({ Size = UDim2.new(1, 0, 0, 28), Text = caption, TextColor3 = COLORS.ready, LayoutOrder = order })
	h.Parent = parent
end

local function note(parent: Instance, caption: string): TextLabel
	order += 1
	local n = text({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = caption,
		TextColor3 = COLORS.muted,
		TextSize = 16,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Font = Enum.Font.BuilderSansMedium,
		LayoutOrder = order,
	})
	n.Parent = parent
	return n
end

-- Buttons sit at the right end of a row, right to left.
local function rowButtons(r: Frame, list: { TextButton })
	local x = -8
	for i = #list, 1, -1 do
		local b = list[i]
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, x, 0.5, 0)
		b.Parent = r
		x -= b.Size.X.Offset + 6
	end
end

local PLACE_COLORS = { here = COLORS.hp, online = COLORS.blue, offline = COLORS.cooling }
local PLACE_TEXT = { here = "In this server", online = "Playing", offline = "Offline" }

local function dot(r: Frame, place: string)
	make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = PLACE_COLORS[place] or COLORS.cooling,
		BorderSizePixel = 0,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) }).Parent = r
end

-- A button that asks "Sure?" on the first tap.
local function confirmButton(id: string, caption: string, width: number, onConfirm: () -> ()): TextButton
	local b = button(if armed == id then "Sure?" else caption, COLORS.red, width)
	b.Activated:Connect(function()
		if armed == id then
			armed = nil
			onConfirm()
		else
			armed = id
			draw()
		end
	end)
	return b
end

local function act(action: string, arg: any?)
	task.spawn(function()
		call(action, arg)
		draw()
	end)
end

local function showProfile(userId: number)
	task.spawn(function()
		local reply = call("profile", userId, true)
		if reply and reply.ok then
			profile = reply.result
			draw()
		end
	end)
end

-- A "Party" invite button for a friend or guildmate, or nil when they can't be invited right now.
local function partyButton(userId: number): TextButton?
	local party = state and state.party
	if party then
		if not party.isLeader or #party.members >= party.max then
			return nil
		end
		for _, m in party.members do
			if m.userId == userId then
				return nil
			end
		end
	end
	local b = button("Party", COLORS.purple, 70)
	b.Activated:Connect(function()
		act("partyInvite", userId)
	end)
	return b
end

local function drawParty(s: ScrollingFrame)
	for _, invite in state.partyInvites or {} do
		local r = row(s)
		text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -230, 1, 0), Text = `{invite.from} invites you to a party` }).Parent = r
		local yes = button("Join", COLORS.green, 80)
		yes.Activated:Connect(function()
			act("partyAccept", invite.id)
		end)
		local no = button("No", COLORS.red, 60)
		no.Activated:Connect(function()
			act("partyDecline", invite.id)
		end)
		rowButtons(r, { yes, no })
	end
	local party = state.party
	if not party then
		return
	end
	heading(s, `Your party ({#party.members}/{party.max})` .. (if party.leaderMoving then "   •   leader changing server..." else ""))
	if party.canFollow then
		local r = row(s)
		text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -150, 1, 0), Text = "Your leader is in another server", TextColor3 = COLORS.active }).Parent = r
		local follow = button("Follow", COLORS.blue, 100)
		follow.Activated:Connect(function()
			act("partyFollow")
		end)
		rowButtons(r, { follow })
	end
	for _, m in party.members do
		local r = row(s)
		dot(r, m.place)
		local me = m.userId == player.UserId
		text({ Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -260, 1, 0), Text = m.name .. (if m.isLeader then "  (leader)" else "") .. (if me then "  (you)" else "") }).Parent = r
		local list = {}
		if me then
			table.insert(list, confirmButton("partyLeave", "Leave", 80, function()
				act("partyLeave")
			end))
		else
			local look = button("Profile", COLORS.panelLight, 80)
			look.Activated:Connect(function()
				showProfile(m.userId)
			end)
			table.insert(list, look)
			if party.isLeader then
				table.insert(list, confirmButton("partyKick" .. m.userId, "Remove", 84, function()
					act("partyKick", m.userId)
				end))
			end
		end
		rowButtons(r, list)
	end
end

-- Profile card --------------------------------------------------------------------------------

local function drawProfile()
	local p = profile
	local s = scroller(50)
	local back = button("Back", COLORS.panelLight, 90)
	back.Position = UDim2.fromOffset(10, 8)
	back.Parent = body
	back.Activated:Connect(function()
		profile = nil
		draw()
	end)
	text({ Position = UDim2.fromOffset(112, 8), Size = UDim2.new(1, -130, 0, 34), Text = `{p.display or p.name}  @{p.name}`, TextSize = 22 }).Parent = body
	heading(s, "Player")
	local index = if p.indexTotal then `Index {p.heroes}/{p.indexTotal}` else `Heroes {p.heroes}`
	note(s, `Level {p.level}   •   {index}   •   Campaign stage {p.stage}`)
	note(s, `Tower best floor {p.towerBest}   •   Duo Tower best {p.duoBest}`)
	note(s, if p.guild then `Guild: {p.guild}` else "Not in a guild")
	-- Top team: the 5 strongest heroes. Cards saved before 2026-12-19 don't have it.
	if p.top and #p.top > 0 then
		heading(s, `Top team   •   Power {p.topPower}`)
		for _, hero in p.top do
			local def = HeroData[hero.id]
			local r = row(s, 38)
			text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.5, -12, 1, 0), Text = if def then def.name or hero.id else hero.id }).Parent = r
			text({
				Position = UDim2.new(0.5, 0, 0, 0),
				Size = UDim2.new(0.5, -12, 1, 0),
				Text = `Lv {hero.level}   {string.rep("★", hero.stars or 1)}   Power {hero.power}`,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = if def then UIKit.RARITY_COLORS[def.rarity] or COLORS.muted else COLORS.muted,
				TextSize = 16,
			}).Parent = r
		end
	end
	heading(s, `Campaign team   •   Power {p.power}`)
	for _, side in { "Front", "Back" } do
		local names = {}
		for _, hero in (p.team and p.team[side]) or {} do
			local def = HeroData[hero.id]
			table.insert(names, `{if def then def.name or hero.id else hero.id} Lv{hero.level} {string.rep("★", hero.stars or 1)}`)
		end
		note(s, `{side}: {if #names > 0 then table.concat(names, ",  ") else "empty"}`)
	end
	if not p.isFriend and p.userId ~= player.UserId then
		local r = row(s)
		local add = button("Add friend", COLORS.green, 130)
		add.Activated:Connect(function()
			act("addFriend", p.userId)
		end)
		rowButtons(r, { add })
	end
end

-- Friends tab ---------------------------------------------------------------------------------

local function drawFriends()
	local name = box("Roblox username", 220, 20)
	name.Position = UDim2.fromOffset(10, 8)
	name.Parent = body
	local add = button("Add", COLORS.green, 70)
	add.Position = UDim2.fromOffset(236, 8)
	add.Parent = body
	add.Activated:Connect(function()
		if name.Text ~= "" then
			act("addFriend", name.Text)
		end
	end)
	local gifts = button(if state.gifts > 0 then `Open gifts ({state.gifts})` else "No gifts", if state.gifts > 0 then COLORS.yellow else COLORS.cooling, 160)
	gifts.Position = UDim2.fromOffset(316, 8)
	gifts.Parent = body
	gifts.Activated:Connect(function()
		act("claimGifts")
	end)
	local sendAll = button("Send all gifts", COLORS.pink, 150)
	sendAll.Position = UDim2.fromOffset(484, 8)
	sendAll.Parent = body
	sendAll.Activated:Connect(function()
		act("giftAll")
	end)
	local invite = button("Invite", COLORS.blue, 84)
	invite.Position = UDim2.fromOffset(642, 8)
	invite.Parent = body
	invite.Activated:Connect(function()
		task.spawn(function()
			local ok, can = pcall(function()
				return RobloxSocial:CanSendGameInviteAsync(player)
			end)
			if ok and can then
				pcall(function()
					RobloxSocial:PromptGameInvite(player)
				end)
			else
				say("Invites aren't available right now")
			end
		end)
	end)

	local s = scroller(50)
	do
		-- Look up anyone's profile by Roblox username.
		local r = row(s, 46)
		local who = box("Look up a player's profile", 300, 20)
		who.AnchorPoint = Vector2.new(0, 0.5)
		who.Position = UDim2.new(0, 6, 0.5, 0)
		who.Parent = r
		local view = button("View", COLORS.blue, 80)
		view.Activated:Connect(function()
			if who.Text ~= "" then
				local name = who.Text
				task.spawn(function()
					local reply = call("profile", name, true)
					if reply and reply.ok then
						profile = reply.result
						draw()
					end
				end)
			end
		end)
		rowButtons(r, { view })
	end
	drawParty(s)
	if #state.requests > 0 then
		heading(s, `Friend requests ({#state.requests})`)
		for _, request in state.requests do
			local r = row(s)
			text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -300, 1, 0), Text = request.name }).Parent = r
			local yes = button("Accept", COLORS.green, 90)
			yes.Activated:Connect(function()
				act("accept", request.userId)
			end)
			local no = button("Decline", COLORS.red, 90)
			no.Activated:Connect(function()
				act("decline", request.userId)
			end)
			local look = button("Profile", COLORS.panelLight, 90)
			look.Activated:Connect(function()
				showProfile(request.userId)
			end)
			rowButtons(r, { look, yes, no })
		end
	end
	if state.here and #state.here > 0 then
		heading(s, `In this server ({#state.here})`)
		for _, other in state.here do
			local r = row(s)
			text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -260, 1, 0), Text = `{other.display}  @{other.name}` }).Parent = r
			local list = {}
			local look = button("Profile", COLORS.panelLight, 80)
			look.Activated:Connect(function()
				showProfile(other.userId)
			end)
			table.insert(list, look)
			if not other.isFriend then
				local addButton = button(if other.requested then "Asked" else "Add", if other.requested then COLORS.cooling else COLORS.green, 70)
				addButton.Activated:Connect(function()
					if not other.requested then
						act("addFriend", other.userId)
					end
				end)
				table.insert(list, addButton)
			end
			rowButtons(r, list)
		end
	end
	heading(s, `Friends ({#state.friends})   •   gifts are {Social.GiftGold} gold, open {state.giftsLeft} more today`)
	if #state.friends == 0 then
		note(s, "No friends here yet. Add players by their Roblox username, or invite your Roblox friends. Roblox friends show up here while they're playing Riftfall.")
	end
	for _, friend in state.friends do
		local r = row(s)
		dot(r, friend.place)
		local kind = if friend.kind == "Roblox" then "Roblox friend" elseif friend.kind == "Both" then "Friend • Roblox" else "Friend"
		text({ Position = UDim2.fromOffset(30, 3), Size = UDim2.new(1, -420, 0, 22), Text = friend.name }).Parent = r
		text({
			Position = UDim2.fromOffset(30, 24),
			Size = UDim2.new(1, -420, 0, 18),
			Text = `{PLACE_TEXT[friend.place]}   •   {kind}`,
			TextColor3 = COLORS.muted,
			TextSize = 14,
			Font = Enum.Font.BuilderSansMedium,
		}).Parent = r
		local list = {}
		local look = button("Profile", COLORS.panelLight, 80)
		look.Activated:Connect(function()
			showProfile(friend.userId)
		end)
		table.insert(list, look)
		local gift = button(if friend.giftSent then "Sent" else "Gift", if friend.giftSent then COLORS.cooling else COLORS.yellow, 70)
		gift.Active = not friend.giftSent
		gift.Activated:Connect(function()
			if not friend.giftSent then
				act("gift", friend.userId)
			end
		end)
		table.insert(list, gift)
		local inviteButton = if friend.place ~= "offline" then partyButton(friend.userId) else nil
		if inviteButton then
			table.insert(list, inviteButton)
		end
		if friend.canJoin then
			local join = button("Join", COLORS.blue, 70)
			join.Activated:Connect(function()
				act("join", friend.userId)
			end)
			table.insert(list, join)
		end
		if friend.kind ~= "Roblox" then
			table.insert(list, confirmButton("unfriend" .. friend.userId, "Remove", 84, function()
				act("unfriend", friend.userId)
			end))
		end
		rowButtons(r, list)
	end
end

-- Guild tab -----------------------------------------------------------------------------------

-- Asks the server for the list again (the top guilds, or the last search). Keeps showing the old list meanwhile.
-- Another social request may still be running (call returns nil then), so it tries a few times.
local function fetchGuilds()
	if guildLoading then
		return
	end
	guildLoading = true
	local query = guildQuery
	task.spawn(function()
		local reply
		for _ = 1, GuildBrowse.RETRIES do
			reply = if query then call("search", query) else call("browse", nil, true)
			if reply then
				break
			end
			task.wait(GuildBrowse.RETRY_WAIT)
		end
		guildLoading = false
		if query ~= guildQuery then
			draw() -- the player searched for something else meanwhile: drawing fetches that instead
			return
		end
		if reply and reply.ok then
			guildList, guildFailed = reply.result, false
		elseif query then
			guildList, guildFailed = {}, false -- "No guild has that name" was already said
		else
			guildFailed = guildList == nil
		end
		guildFetchedAt = os.clock()
		draw()
	end)
end

local function drawGuildList(s: ScrollingFrame)
	if GuildBrowse.stale(guildFetchedAt, os.clock()) then
		fetchGuilds()
	end
	if not guildList then
		note(s, if guildFailed then "Couldn't load guilds. Tap Top guilds to try again." else "Loading guilds...")
		return
	end
	if #guildList == 0 then
		note(s, if guildQuery then "No guild has that name." else "No guilds found. Start the first one!")
	end
	for _, g in guildList do
		local r = row(s, 54)
		text({ Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -170, 0, 24), Text = `{g.name}   Lv {g.level}   •   {g.members}/{Social.GuildMaxMembers}` }).Parent = r
		text({
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -170, 0, 20),
			Text = if g.about and g.about ~= "" then g.about else (if g.open then "Anyone can join" else "Asks to join"),
			TextColor3 = COLORS.muted,
			TextSize = 14,
			Font = Enum.Font.BuilderSansMedium,
		}).Parent = r
		local label, kind = GuildBrowse.joinButton(g, state.appliedTo)
		local join = button(label, if kind == "asked" then COLORS.cooling elseif kind == "join" then COLORS.green else COLORS.blue, 130)
		join.Activated:Connect(function()
			if kind ~= "asked" then
				guildFetchedAt = nil -- whatever the answer, the list may be out of date: fetch it again
				act("joinGuild", g.id)
			end
		end)
		rowButtons(r, { join })
	end
end

local function drawNoGuild()
	local s = scroller(10)
	heading(s, "Start a guild")
	if state.level < Social.GuildCreateLevel then
		note(s, `Reach player level {Social.GuildCreateLevel} to start your own guild. You can join one at any level.`)
	else
		local r = row(s, 92)
		local name = box(`Guild name ({Social.GuildNameMin}-{Social.GuildNameMax} letters)`, 300, Social.GuildNameMax)
		name.Position = UDim2.fromOffset(8, 8)
		name.Parent = r
		local about = box("About (optional)", 420, Social.GuildAboutMax)
		about.Position = UDim2.fromOffset(8, 50)
		about.Parent = r
		keep(name, "newName")
		keep(about, "newAbout")
		local open = drafts.newOpen ~= false
		local openButton = button(if open then "Anyone can join" else "Ask to join", if open then COLORS.green else COLORS.blue, 170)
		openButton.Position = UDim2.fromOffset(318, 8)
		openButton.Parent = r
		openButton.Activated:Connect(function()
			open = not open
			drafts.newOpen = open
			openButton.Text = if open then "Anyone can join" else "Ask to join"
			openButton.BackgroundColor3 = if open then COLORS.green else COLORS.blue
		end)
		local create = button("Create (free)", COLORS.yellow, 140)
		create.AnchorPoint = Vector2.new(1, 0)
		create.Position = UDim2.new(1, -8, 0, 50)
		create.Parent = r
		create.Activated:Connect(function()
			act("createGuild", { name = name.Text, about = about.Text, open = open })
		end)
	end
	heading(s, "Find a guild")
	local r = row(s, 50)
	local search = box("Guild name", 300, Social.GuildNameMax)
	search.Position = UDim2.fromOffset(8, 8)
	search.Parent = r
	keep(search, "search")
	local go = button("Search", COLORS.blue, 100)
	go.Position = UDim2.fromOffset(316, 8)
	go.Parent = r
	go.Activated:Connect(function()
		if search.Text == "" then
			return
		end
		guildQuery, guildList, guildFetchedAt, guildFailed = search.Text, nil, nil, false
		draw()
	end)
	local top = button("Top guilds", COLORS.panelLight, 120)
	top.Position = UDim2.fromOffset(424, 8)
	top.Parent = r
	top.Activated:Connect(function()
		guildQuery, guildList, guildFetchedAt, guildFailed = nil, nil, nil, false
		draw()
	end)
	drawGuildList(s)
end

-- "2d 5h" until the goals change (never less than "1h").
local function timeLeft(seconds: number): string
	local hours = math.max(1, math.ceil(seconds / 3600))
	return if hours >= 24 then `{hours // 24}d {hours % 24}h` else `{hours}h`
end

-- This week's goals: the guild fills them together, and everyone who helped collects the coins.
local function drawGoals(s: ScrollingFrame)
	local goals = state.goals
	if not goals or #goals.goals == 0 then
		return
	end
	heading(s, `Weekly goals   •   New ones in {timeLeft(goals.resetIn)}`)
	for _, goal in goals.goals do
		local r = row(s, 58)
		text({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -200, 0, 22), Text = goal.text }).Parent = r
		text({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -184, 0, 32),
			Size = UDim2.fromOffset(230, 18),
			Text = `{goal.progress} / {goal.goal}   •   You: {goal.mine}`,
			TextColor3 = COLORS.muted,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Right,
		}).Parent = r
		local bar = make("Frame", {
			Position = UDim2.fromOffset(12, 36),
			Size = UDim2.new(1, -440, 0, 10),
			BackgroundColor3 = COLORS.bg,
			BorderSizePixel = 0,
		}, { corner(5) :: Instance })
		bar.Parent = r
		if goal.progress > 0 then
			make("Frame", {
				Size = UDim2.fromScale(math.clamp(goal.progress / goal.goal, 0.02, 1), 1),
				BackgroundColor3 = if goal.done then COLORS.hp else COLORS.active,
				BorderSizePixel = 0,
			}, { corner(5) :: Instance }).Parent = bar
		end
		if goal.canClaim then
			local collect = button(`Collect {goal.coins} coins`, COLORS.green, 160)
			collect.Activated:Connect(function()
				act("claimGuildGoal", goal.id)
			end)
			rowButtons(r, { collect })
		else
			text({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(160, 34),
				Text = if goal.claimed then "Collected"
					elseif goal.done then "You didn't help"
					elseif goal.mine > 0 then `Reward: {goal.coins} coins`
					else `Help for {goal.coins} coins`,
				TextColor3 = COLORS.muted,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Center,
			}).Parent = r
		end
	end
end

local function drawGuild()
	local g = state.guild
	if not g then
		drawNoGuild()
		return
	end
	local mine = g.myRole
	local rank = Social.RoleRank[mine] or 1
	local s = scroller(10)
	heading(s, `{g.name}   •   Level {g.level}   •   {#g.members}/{Social.GuildMaxMembers} members`)
	local xpText = if g.nextXp then `Guild XP {g.xp} / {g.nextXp}` else `Guild XP {g.xp} (top level)`
	note(s, `{xpText}   •   Gold bonus +{math.round(g.bonus * 100)}%   •   {if g.open then "Anyone can join" else "Asks to join"}`)
	if g.about and g.about ~= "" then
		note(s, g.about)
	end
	do
		local r = row(s, 46)
		local check = button(if state.checkedIn then "Checked in today" else `Check in (+{Social.CheckInCoins} coins)`, if state.checkedIn then COLORS.cooling else COLORS.green, 220)
		check.Activated:Connect(function()
			if not state.checkedIn then
				act("checkIn")
			end
		end)
		text({
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -470, 1, 0),
			Text = `From play today: {state.pointsToday}/{Social.DailyPointCap}`,
			TextColor3 = COLORS.muted,
			TextSize = 15,
			Font = Enum.Font.BuilderSansMedium,
		}).Parent = r
		local leave = confirmButton("leave", "Leave guild", 120, function()
			guildFetchedAt = nil
			act("leaveGuild")
		end)
		rowButtons(r, { check, leave })
	end
	drawGoals(s)
	if mine == "Leader" then
		local r = row(s, 50)
		local about = box("Change the About text", 380, Social.GuildAboutMax)
		about.Position = UDim2.fromOffset(8, 8)
		about.Parent = r
		keep(about, "about", g.about)
		local save = button("Save", COLORS.green, 70)
		save.Activated:Connect(function()
			act("editGuild", { about = about.Text })
		end)
		local openButton = button(if g.open then "Make ask-to-join" else "Make open", COLORS.blue, 170)
		openButton.Activated:Connect(function()
			act("editGuild", { open = not g.open })
		end)
		rowButtons(r, { save, openButton })
	end
	if rank >= 2 and #g.requests > 0 then
		heading(s, `Join requests ({#g.requests})`)
		for _, request in g.requests do
			local r = row(s)
			text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -300, 1, 0), Text = request.name }).Parent = r
			local look = button("Profile", COLORS.panelLight, 80)
			look.Activated:Connect(function()
				showProfile(request.userId)
			end)
			local yes = button("Accept", COLORS.green, 90)
			yes.Activated:Connect(function()
				act("acceptMember", request.userId)
			end)
			local no = button("Decline", COLORS.red, 90)
			no.Activated:Connect(function()
				act("declineMember", request.userId)
			end)
			rowButtons(r, { look, yes, no })
		end
	end
	heading(s, "Members")
	for _, m in g.members do
		local r = row(s)
		dot(r, m.place)
		local me = m.userId == player.UserId
		text({ Position = UDim2.fromOffset(30, 3), Size = UDim2.new(1, -470, 0, 22), Text = m.name .. (if me then " (you)" else "") }).Parent = r
		text({
			Position = UDim2.fromOffset(30, 24),
			Size = UDim2.new(1, -470, 0, 18),
			Text = `{m.role}   •   {m.xp} guild XP   •   {PLACE_TEXT[m.place]}`,
			TextColor3 = if m.role == "Leader" then COLORS.ready elseif m.role == "Officer" then COLORS.active else COLORS.muted,
			TextSize = 14,
			Font = Enum.Font.BuilderSansMedium,
		}).Parent = r
		local list = {}
		if not me then
			local look = button("Profile", COLORS.panelLight, 76)
			look.Activated:Connect(function()
				showProfile(m.userId)
			end)
			table.insert(list, look)
			local invite = if m.place ~= "offline" then partyButton(m.userId) else nil
			if invite then
				invite.Size = UDim2.fromOffset(64, 34)
				table.insert(list, invite)
			end
			if m.canJoin then
				local join = button("Join", COLORS.blue, 60)
				join.Activated:Connect(function()
					act("join", m.userId)
				end)
				table.insert(list, join)
			end
			local theirRank = Social.RoleRank[m.role] or 1
			if mine == "Leader" then
				if m.role == "Member" then
					local up = button("Officer", COLORS.green, 80)
					up.Activated:Connect(function()
						act("promote", m.userId)
					end)
					table.insert(list, up)
				else
					local down = button("Member", COLORS.panelLight, 80)
					down.Activated:Connect(function()
						act("demote", m.userId)
					end)
					table.insert(list, down)
				end
				table.insert(list, confirmButton("lead" .. m.userId, "Leader", 76, function()
					act("makeLeader", m.userId)
				end))
			end
			if rank > theirRank then
				table.insert(list, confirmButton("kick" .. m.userId, "Kick", 60, function()
					act("kick", m.userId)
				end))
			end
		end
		rowButtons(r, list)
	end
end

-- Chat tab ------------------------------------------------------------------------------------

local chatScroller: ScrollingFrame? = nil

local function addChatLine(s: ScrollingFrame, m: any)
	local empty = s:FindFirstChild("EmptyNote")
	if empty then
		empty:Destroy()
	end
	order += 1
	local mine = m.u == player.UserId
	local line = text({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		RichText = false,
		Text = `{m.n}: {Social.chatPreset(m.p) or ""}`,
		TextSize = 16,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Font = Enum.Font.BuilderSansMedium,
		TextColor3 = if mine then COLORS.active else COLORS.text,
		LayoutOrder = order,
	})
	line.Parent = s
end

local function scrollToEnd(s: ScrollingFrame)
	task.defer(function()
		s.CanvasPosition = Vector2.new(0, math.max(0, s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y))
	end)
end

local function drawChat()
	if not state.guild then
		local s = scroller(10)
		note(s, "Join a guild to chat with its members, in any server.")
		return
	end
	if chatGuild ~= state.guild.id then
		chatLoaded = false
		chat = {}
	end
	if not chatLoaded then
		local s = scroller(10)
		note(s, "Loading chat...")
		task.spawn(function()
			local reply = call("chatHistory", nil, true)
			if reply and reply.ok then
				chat = reply.result.messages or {}
				chatLoaded = true
				chatGuild = state.guild and state.guild.id
				draw()
			end
		end)
		return
	end
	-- Tap a line to send it (preset lines only, Earl 2026-12-18). Four rows of four buttons.
	local PER_ROW, ROW_H, GAP = 4, 34, 6
	local rows = math.ceil(#Social.ChatPresets / PER_ROW)
	local pad = rows * (ROW_H + GAP) + 14
	local s = scroller(10, pad)
	chatScroller = s
	if #chat == 0 then
		note(s, "No messages yet. Say hi to your guild!").Name = "EmptyNote"
	end
	for _, m in chat do
		addChatLine(s, m)
	end
	scrollToEnd(s)
	local grid = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -8),
		Size = UDim2.new(1, -20, 0, rows * (ROW_H + GAP) - GAP),
		BackgroundTransparency = 1,
	}, {
		make("UIGridLayout", {
			CellSize = UDim2.new(1 / PER_ROW, -GAP, 0, ROW_H),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	grid.Parent = body
	for i, preset in Social.ChatPresets do
		local b = button(preset.text, COLORS.panelLight, 100)
		b.LayoutOrder = i
		b.TextSize = 15
		b.TextScaled = false
		b.TextTruncate = Enum.TextTruncate.AtEnd
		b.Parent = grid
		b.Activated:Connect(function()
			task.spawn(call, "chat", preset.id, true)
		end)
	end
end

-- Shop tab ------------------------------------------------------------------------------------

local function drawShop()
	local s = scroller(10)
	heading(s, `Guild coins: {state.coins}`)
	note(s, `Earn coins by checking in to your guild each day, from weekly guild goals and by playing (1 coin for every {Social.PlayerXpPerPoint} player XP, up to {Social.DailyPointCap} a day). Limits reset every Monday.`)
	if not state.guild then
		note(s, "Join a guild to use the guild shop.")
	end
	for _, item in state.shop do
		local r = row(s)
		text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -330, 1, 0), Text = item.name }).Parent = r
		text({
			Position = UDim2.new(1, -320, 0, 0),
			Size = UDim2.fromOffset(160, 46),
			Text = `{item.left}/{item.perWeek} this week`,
			TextColor3 = COLORS.muted,
			TextSize = 14,
			Font = Enum.Font.BuilderSansMedium,
		}).Parent = r
		local can = state.guild and item.left > 0 and state.coins >= item.cost
		local buy = button(`{item.cost} coins`, if can then COLORS.yellow else COLORS.cooling, 120)
		buy.Activated:Connect(function()
			act("buy", item.id)
		end)
		rowButtons(r, { buy })
	end
end

-- Drawing -------------------------------------------------------------------------------------

-- Which page is up. A redraw of the same page stays where it was scrolled to.
local function pageKey(): string
	return tab .. (if profile then tostring(profile.userId) else "") .. (if state and state.guild then "G" else "")
end
local drawn, page = nil :: string?, nil :: ScrollingFrame?

draw = function()
	if not gui.Enabled then
		return
	end
	waiting = false
	local at = if page and page.Parent and drawn == pageKey() then page.CanvasPosition else nil
	for name, b in tabButtons do
		local badge = 0
		if state and name == "Friends" then
			badge = #state.requests + #(state.partyInvites or {}) + (if state.gifts > 0 then 1 else 0)
		elseif state and name == "Guild" and state.guild then
			badge = (if (Social.RoleRank[state.guild.myRole] or 1) >= 2 then #state.guild.requests else 0) + (if state.goals and state.goals.hasClaim then 1 else 0)
		end
		b.Text = if badge > 0 then `{name} •` else name
		UIKit.tab(b, name == tab)
	end
	clear()
	chatScroller = nil
	order = 0
	if not state then
		local s = scroller(10)
		note(s, "Loading...")
		return
	end
	if profile then
		drawProfile()
	elseif tab == "Friends" then
		drawFriends()
	elseif tab == "Guild" then
		drawGuild()
	elseif tab == "Chat" then
		drawChat()
	else
		drawShop()
	end
	drawn, page = pageKey(), body:FindFirstChildOfClass("ScrollingFrame")
	local new = page
	if at and at.Y > 0 and new and new ~= chatScroller then
		new.CanvasPosition = at
		task.defer(function() -- the list only has its full height after a layout pass
			new.CanvasPosition = at
		end)
	end
end

local function open()
	gui.Enabled = true
	profile = nil
	armed = nil
	guildFetchedAt = nil -- keep showing the last list while a fresh one loads
	draw()
	task.spawn(function()
		call("refresh", nil, true)
		draw()
	end)
end

local function hide()
	gui.Enabled = false
	profile = nil
	armed = nil
	table.clear(drafts)
end

local close = UIKit.closeButton(window, hide) -- the dark background no longer closes the window
fitted = function()
	body.Size = UDim2.new(1, -28, 1, if small then -66 else -104)
	local least = close:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	least.MinSize = if small then Vector2.new(46, 46) else Vector2.new(36, 36)
end
fitted()

socialEvent.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "chat" then
		table.insert(chat, data)
		while #chat > Social.ChatKeep do
			table.remove(chat, 1)
		end
		if chatScroller and chatScroller.Parent and tab == "Chat" and not profile then
			addChatLine(chatScroller, data)
			scrollToEnd(chatScroller)
		end
	elseif kind == "changed" then
		if gui.Enabled then
			task.spawn(function()
				call("state", nil, true)
				-- Keep the chat box (and what is typed in it) unless the guild changed.
				if not state or tab ~= "Chat" or not state.guild or chatGuild ~= state.guild.id then
					if typing() then
						waiting = true
					else
						draw()
					end
				end
			end)
		end
	end
end)

-- The hub's Social button fires this.
local opener = Instance.new("BindableEvent")
opener.Name = "OpenSocial"
opener.Event:Connect(open)
opener.Parent = playerGui

gui.Parent = playerGui
