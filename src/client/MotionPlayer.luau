-- Plays a hero's full motion set: every move and its effects, from one embedded sheet (no uploads needed).
-- A set is a folder with Rig, Sheet1.., Clips1.. and Effects1.., built by art/HeroSheets/<Hero>/Motion/export.js.
-- Guard (GuardArt) and Skater (SkaterMotion) use it: local Player = MotionPlayer.new(folder, "Guard")
local run = game:GetService("RunService")
local enc = game:GetService("EncodingService")

local MotionPlayer = {}
local WHITE = Color3.new(1, 1, 1)
local USUAL_GROUND = 1306 -- where most heroes' feet stand on the 1440 px artboard, which the screens count on

function MotionPlayer.new(folder, hero)
	local Rig = require(folder:WaitForChild("Rig"))
	local Player = {}
	local GROUND = Rig.ground / 1440 -- where the feet stand on the artboard
	local DRAWN = Rig.drawn -- stage pixels per art pixel when the effects were drawn
	local PIECES = #Rig.pieces

	local function unpackFiles(name, count)
		local chunks = table.create(count)
		for i = 1, count do
			chunks[i] = require(folder:WaitForChild(name .. i, 8))
		end
		return enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(table.concat(chunks))), (Enum :: any).CompressionAlgorithm.Zstd)
	end

	---------------------------------------------------------------- the sheet, shared by every figure and effect on screen
	local image, content
	local users = 0
	local function acquire(view)
		if not image then
			local ok, problem = pcall(function()
				local size = Vector2.new(Rig.edge, Rig.edge)
				local pixels = unpackFiles("Sheet", Rig.sheets)
				assert(buffer.len(pixels) == Rig.edge * Rig.edge * 4, hero .. " sheet has the wrong size")
				local made = assert(
					require(script.Parent:WaitForChild("ImageMemory")).create(size, "Unit sheet " .. hero .. " motion"),
					hero .. " image memory unavailable"
				)
				made:WritePixelsBuffer(Vector2.zero, size, pixels)
				image, content = made, Content.fromObject(made)
			end)
			if not ok then
				warn(hero .. " motion set unavailable, using the first moves. ", problem)
				return false
			end
		end
		users += 1
		view.Destroying:Once(function()
			users -= 1
			task.delay(1.5, function()
				if users == 0 and image then
					require(script.Parent:WaitForChild("ImageMemory")).free(image)
					image, content = nil, nil
				end
			end)
		end)
		return true
	end

	---------------------------------------------------------------- moves
	local packed
	local ready = {}
	-- Each clip holds five columns per layer (x, y, width, height, turn) and one for how solid the figure is.
	local function load(name)
		local info = Rig.clips[name]
		if not info then
			name = "Idle"
			info = Rig.clips.Idle
		end
		local columns = ready[name]
		if not columns then
			packed = packed or unpackFiles("Clips", Rig.clipFiles)
			columns = table.create(PIECES * 5 + 1)
			local at = info.at
			for c = 1, PIECES * 5 + 1 do
				local scale = if c > PIECES * 5 then 1000 else Rig.scale[(c - 1) % 5 + 1]
				local still, value = buffer.readi16(packed, at) == 1, buffer.readi16(packed, at + 2)
				at += 4
				if still then
					columns[c] = value / scale
				else
					local list = table.create(info.frames)
					list[1] = value / scale
					for k = 2, info.frames do
						value += buffer.readi16(packed, at)
						at += 2
						list[k] = value / scale
					end
					columns[c] = list
				end
			end
			ready[name] = columns
		end
		return info, columns, name
	end

	local actors = setmetatable({}, { __mode = "k" }) -- body frame -> actor, so effects can follow it

	local function label(parent, z)
		local view = Instance.new("ImageLabel")
		view.BackgroundTransparency = 1
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.ScaleType = Enum.ScaleType.Stretch
		view.ZIndex = z
		view.ImageContent = content
		view.Parent = parent
		return view
	end

	function Player.actor(parent, scale, static)
		local stage = Instance.new("Frame")
		stage.Name = hero
		stage.AnchorPoint = Vector2.new(0.5, 0.5)
		stage.Position = UDim2.fromScale(0.5, 0.5)
		stage.Size = UDim2.fromScale(scale or 1, scale or 1)
		stage.BackgroundTransparency = 1
		Instance.new("UIAspectRatioConstraint", stage).AspectRatio = 1
		if not acquire(stage) then
			stage:Destroy()
			return nil
		end
		stage.Parent = parent

		local views = table.create(PIECES)
		for i, piece in Rig.pieces do
			local view = label(stage, i)
			view.Name = piece[1]
			view.ImageRectOffset = Vector2.new(piece[2], piece[3])
			view.ImageRectSize = Vector2.new(piece[4], piece[5])
			views[i] = view
		end

		local info, columns, clip = load("Idle")
		local elapsed, rate, blend = 0, 1, 0
		local now, was = table.create(PIECES * 5 + 1, 0), nil
		local field, target = nil, nil
		local group, spread = nil, 1 -- a CanvasGroup while fading, so the layers fade as one figure
		local actor = { shift = 0, stage = stage }
		local rest = "Idle" -- what plays between moves
		local raised = false

		local function mount(faded)
			if faded and not group then
				group = Instance.new("CanvasGroup")
				group.Name = "Fade"
				group.BackgroundTransparency = 1
				group.AnchorPoint = Vector2.new(0.5, 0.5)
				group.Position = UDim2.fromScale(0.5, 0.5)
				group.Size = UDim2.fromScale(2, 2)
				group.Parent = stage
				spread = 2
				for _, view in views do view.Parent = group end
			elseif not faded and group then
				for _, view in views do view.Parent = stage end
				group:Destroy()
				group, spread = nil, 1
			end
		end

		local function draw()
			local frame = math.clamp(elapsed / info.seconds, 0, 1) * (info.frames - 1)
			local index = math.min(math.floor(frame), info.frames - 2)
			local alpha = frame - index
			local weight = 1
			if was then
				weight = math.clamp(elapsed / blend, 0, 1)
				weight = weight * weight * (3 - 2 * weight)
				if weight >= 1 then was = nil end
			end
			for c, column in columns do
				local value = column
				if type(column) == "table" then
					local a = column[index + 1]
					local b = column[index + 2]
					-- A picture that appears or vanishes (a new face, the free hand) does it at once instead of growing.
					value = if c % 5 == 3 and (a == 0) ~= (b == 0) then a else a + (b - a) * alpha
				end
				if was and not (c % 5 == 3 and c < PIECES * 5 and (was[c] == 0) ~= (value == 0)) then
					local step = value - was[c]
					if c % 5 == 0 and c <= PIECES * 5 then step = (step + 180) % 360 - 180 end
					value = was[c] + step * weight
				end
				now[c] = value
			end
			-- run to the target and back
			local shift = 0
			if info.dash and target and target.Parent and field and field.Parent and stage.AbsoluteSize.X > 0 then
				local from = parent.AbsolutePosition.X + parent.AbsoluteSize.X * 0.5
				local to = target.AbsolutePosition.X + target.AbsoluteSize.X * 0.5
				local way = if to >= from then 1 else -1
				local a = info.dash[index + 1]
				local gap = info.stop * stage.AbsoluteSize.X / 1440 / DRAWN
				-- When the target is already closer than arm's length the hit lands from where the hero stands.
				shift = way * math.max(0, math.abs(to - from) - gap) * (a + (info.dash[index + 2] - a) * alpha)
			end
			-- Only the run moves the figure here: a screen may have raised it so that its feet meet the shadow.
			-- A hero whose feet stand higher or lower on the artboard gets that difference on top, once.
			local high = stage.Position.Y.Scale
			if high < 0.5 and not raised then
				raised = true
				high -= (Rig.ground - USUAL_GROUND) / 1440 * stage.Size.Y.Scale
			end
			stage.Position = UDim2.new(0.5, shift, high, 0)
			actor.shift = shift

			local solid = now[PIECES * 5 + 1]
			mount(solid < 0.995)
			if group then group.GroupTransparency = 1 - solid end
			for i, view in views do
				local c = i * 5 - 4
				view.Position = UDim2.fromScale(0.5 + (now[c] / 1440 - 0.5) / spread, 0.5 + (now[c + 1] / 1440 - 0.5) / spread)
				view.Size = UDim2.fromScale(now[c + 2] / 1440 / spread, now[c + 3] / 1440 / spread)
				view.Rotation = now[c + 4]
			end
		end

		function actor.play(move, speed)
			was = table.clone(now)
			move = move or "Idle"
			info, columns, clip = load(if move == "Idle" then rest else move)
			blend = if clip == "Hit" or clip == "HeavyHit" then 0.045 elseif info.loop then 0.3 else 0.1
			local solid = columns[PIECES * 5 + 1]
			if now[PIECES * 5 + 1] < 0.5 or (type(solid) == "table" and solid[1] < 0.5) or clip == "BattleEnter" or clip == "Dash" or clip == "Summon" then
				was = nil -- the move starts somewhere else, so there is nothing to ease from
			end
			elapsed, rate, target = 0, speed or 1, nil
			draw()
		end
		-- Resting pose for the hero's state: health from 0 to 1, and whether a turn is being lost.
		function actor.condition(health, frozen)
			local want = if frozen then "Stunned" elseif health < 0.25 then "LowHealth" else "Idle"
			if want == rest then return end
			local resting = clip == rest
			rest = want
			if resting then actor.play("Idle", 1) end
		end
		-- Who the current move runs at.
		function actor.aim(on, body)
			field, target = on, body
		end
		-- Holds one exact moment, from 0 to 1. The summon screen drives it with its own clock.
		function actor.sample(move, phase)
			info, columns, clip = load(move)
			was, target = nil, nil
			elapsed = math.clamp(phase, 0, 0.999999) * info.seconds
			draw()
		end
		function actor.clip()
			return clip
		end
		function actor.seconds(move)
			return load(move).seconds
		end
		draw()
		actors[parent] = actor
		if static then return actor end
		local connection = run.PreRender:Connect(function(dt)
			if not stage.Parent or not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then return end
			elapsed += dt * rate
			if elapsed >= info.seconds then
				if info.loop then
					elapsed %= info.seconds
					was = nil
				elseif info.hold then
					elapsed = info.seconds
				else
					actor.play("Idle", 1)
					return
				end
			end
			draw()
		end)
		stage.Destroying:Once(function() connection:Disconnect() end)
		return actor
	end

	function Player.seconds(move)
		return Rig.clips[move].seconds
	end

	-- Seconds from the start of a move to its hit, at normal speed.
	function Player.impact(move)
		local info = Rig.clips[move]
		return (info and info.hit) or 0.4
	end

	---------------------------------------------------------------- effects
	local effects
	local function script30(move) -- 30 drawings a second: { behind, in front }
		effects = effects or game:GetService("HttpService"):JSONDecode(buffer.tostring(unpackFiles("Effects", Rig.effectFiles)))
		return effects[move]
	end

	-- Feet of a unit on the field, and how many screen pixels one art pixel covers.
	local function ground(body, field)
		local middle = body.AbsolutePosition + body.AbsoluteSize * 0.5 - field.AbsolutePosition
		local actor = actors[body]
		if actor and actor.stage.Parent then
			local side = actor.stage.AbsoluteSize.X
			local center = actor.stage.AbsolutePosition.Y + side * 0.5 - field.AbsolutePosition.Y
			return Vector2.new(middle.X, center + side * (GROUND - 0.5)), side / 1440
		end
		-- A unit without a motion set. Battles draw its art about twice as large as its body, so measure the art.
		for _, art in body:GetChildren() do
			if art:IsA("Frame") and art:FindFirstChildWhichIsA("UIAspectRatioConstraint") and art.AbsoluteSize.X > 0 then
				local side = art.AbsoluteSize.X
				local center = art.AbsolutePosition.Y + side * 0.5 - field.AbsolutePosition.Y
				return Vector2.new(middle.X, center + side * 0.405), side / 1440 -- feet 90.5% of the way down
			end
		end
		local side = math.min(body.AbsoluteSize.X, body.AbsoluteSize.Y)
		return middle + Vector2.new(0, side * 0.44), side / 1440
	end

	-- target is optional. Without one, the drawings that belong on the target are skipped.
	function Player.effect(field, move, speed, source, target, onlyTarget)
		local list = script30(move)
		if not list then return end
		local holder = Instance.new("Frame")
		holder.Name = hero .. "Effect"
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 1)
		holder.ZIndex = 0
		if not acquire(holder) then
			holder:Destroy()
			return
		end
		local front = Instance.new("Frame")
		front.Name = hero .. "Effect"
		front.BackgroundTransparency = 1
		front.Size = UDim2.fromScale(1, 1)
		front.ZIndex = 14
		holder.Parent, front.Parent = field, field
		local pools = { { holder, {} }, { front, {} } }
		local clock, shown, connection = 0, -1, nil
		local stopped = false
		local function stop()
			if stopped then return end
			stopped = true
			if connection then connection:Disconnect() end
			holder:Destroy()
			front:Destroy()
		end
		local function step()
			local index = math.floor(clock * 30) + 1
			if index == shown then return end
			shown = index
			local drawing = list[index]
			if not drawing or not field.Parent or not source.Parent then
				stop()
				return
			end
			local home, unit = ground(source, field)
			local k = unit / DRAWN
			local actor = actors[source]
			local me = home + Vector2.new(if actor then actor.shift else 0, 0)
			local there = if target and target.Parent then ground(target, field) else nil
			for side, entries in drawing do
				local parent, pool = pools[side][1], pools[side][2]
				local used = 0
				for _, v in entries do
					local at = if v[9] == 1 then me elseif v[9] == 2 then home else there
					local x, y, turn = v[2] * k, v[3] * k, v[6]
					if v[9] == 4 then -- a shot on its way from the hand to the target
						local launch = Rig.clips[move].launch
						if not there or not launch then continue end
						local from = me + Vector2.new(launch[1], launch[2]) * k
						local way = there - Vector2.new(0, 130 * k) - from
						at = from + way * (v[2] / 1000)
						x, turn = 0, turn + math.deg(math.atan2(way.Y, way.X))
					end
					if not at or (onlyTarget and v[9] < 3) then continue end
					used += 1
					local view = pool[used]
					if not view then
						view = label(parent, used)
						pool[used] = view
					end
					local sprite = Rig.sprites[v[1]]
					view.ImageRectOffset = Vector2.new(sprite[1], sprite[2])
					view.ImageRectSize = Vector2.new(sprite[3], sprite[4])
					view.ImageColor3 = if v[8] > 0 then Rig.tints[v[8]] else WHITE
					view.ImageTransparency = 1 - v[7] / 100
					view.Position = UDim2.fromOffset(at.X + x, at.Y + y)
					view.Size = UDim2.fromOffset(math.abs(v[4]) * k, v[5] * k)
					-- A mirrored drawing is the same shape turned half way round (every sprite is symmetric top to bottom).
					view.Rotation = turn + (if v[4] < 0 then 180 else 0)
					view.Visible = true
				end
				for i = used + 1, #pool do pool[i].Visible = false end
			end
		end
		connection = run.PreRender:Connect(function(dt)
			clock += dt * speed
			step()
		end)
		step()
		return stop
	end

	-- One call per unit hit or shielded, like every other hero. Returns the seconds until contact.
	local last = setmetatable({}, { __mode = "k" })
	function Player.cast(field, source, target, move, speed)
		local now = os.clock()
		local before = last[source]
		local again = before and before.move == move and now - before.at < 0.1
		if not again then
			last[source] = { move = move, at = now }
			local actor = actors[source]
			if actor then actor.aim(field, target) end
		end
		Player.effect(field, move, speed, source, target, again)
		return Player.impact(move) / speed
	end

	-- How to take a hit. Small ones are soaked, big ones throw the hero back.
	function Player.reaction(event, unit)
		if event.kind or not unit then return "Hit" end -- Burn, Poison and other ticks
		if (event.absorbed or 0) > 0 and Rig.clips.Block then return "Block" end
		if event.amount >= unit.maxHp * 0.25 then return "HeavyHit" end
		if event.amount <= unit.maxHp * 0.08 and Rig.clips.Passive and Rig.soaks then return "Passive" end
		return "Hit"
	end

	-- A move with its own effect and no target: BattleEnter, Victory, HeavyHit, Block, Defeat, Revive, LevelUp and so on.
	function Player.perform(field, source, move, speed)
		local actor = actors[source]
		if actor then actor.play(move, speed or 1) end
		return Player.effect(field, move, speed or 1, source)
	end

	return Player
end

-- Give a hero's art module the full motion set. Every call falls back to the first moves for a body the set
-- couldn't draw (a device out of image memory), so nothing else has to check.
function MotionPlayer.dress(art, folder, hero)
	local ok, player = pcall(MotionPlayer.new, folder, hero)
	if not ok then
		warn(hero .. " motion set unavailable. ", player)
		return art
	end
	local firstActor, firstCast = art.actor, art.cast
	local full = setmetatable({}, { __mode = "k" }) -- bodies drawn by the full set
	art.motion = true
	function art.actor(parent, scale, static)
		local actor = player.actor(parent, scale, static)
		full[parent] = if actor then true else nil
		return actor or firstActor(parent, scale, static)
	end
	art.impact = player.impact
	art.attackCue = player.impact("Attack")
	function art.cast(field, source, target, move, speed)
		if full[source] then return player.cast(field, source, target, move, speed) end
		return firstCast(field, source, target, move, speed)
	end
	-- Entrances, victory, defeat and other moves with no target. Plays nothing for a fallback body.
	function art.perform(field, source, move, speed)
		if not full[source] then return nil end
		return player.perform(field, source, move, speed)
	end
	-- An effect on its own, on any unit. With a target, only what flies there and lands there is drawn.
	function art.effect(field, body, move, speed, target)
		return player.effect(field, move, speed or 1, body, target, target ~= nil)
	end
	-- Which move answers a damage event, and how long the hero takes to fall (nil without the set).
	function art.reaction(source, event, unit)
		return if full[source] then player.reaction(event, unit) else "Hit"
	end
	function art.fall(source)
		return if full[source] then player.seconds("Defeat") else nil
	end
	return art
end

return MotionPlayer
