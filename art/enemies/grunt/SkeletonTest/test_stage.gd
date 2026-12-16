extends Node2D
## Standalone skeleton test. Scrubbing is visual only and never fires impact events.
const CLIPS := ["Idle", "Walk", "Attack", "Lunge", "Hit"]
const RATES := [0.25, 0.5, 1.0, 2.0, 3.0]
const INK := Color("151523")
const PAPER := Color("f6efdf")
const GOLD := Color("f3c883")
const MUTED := Color("b1b1c6")
const JADE := Color("77e2d0")
const FPS := 60.0
@onready var rig := $GruntRig
@onready var player: AnimationPlayer = rig.player
@onready var overlay: Node2D = $Overlay
var font := ThemeDB.fallback_font
var rate_index := 2
var selected := 0
var show_bones := false
var ik := false
var cycle := true
var held := false
var dragging := false
var scrub := false
var bend_side := 1.0
var wrist_angle := 0.0
var cursor := Vector2.ZERO
var buttons := {}
var bar := Rect2()
var screen := Vector2.ZERO
var ui := 1.0
var mip_textures := {}
var previous_time := 0.0
var ground_phase := 0.0
var travel := 0.0
var travel_start := 0.0
var phase_start := 0.0
var walked_loops := 0
var walk_progress := 0.0
var cycle_index := 0
const REEL := [0,1,2,3,4]

func _ready() -> void:
	if get_viewport() == get_tree().root:
		get_window().title = "Riftfall  |  Grunt  |  Forward walk"
	# Keep the source imports untouched while reducing shimmer on small sprites.
	rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for sprite in rig.find_children("*", "Sprite2D") + rig.find_children("*", "Polygon2D"):
		_filter_art(sprite)
	var face: Sprite2D = rig.find_child("ArtHead")
	face.texture_changed.connect(_filter_art.bind(face))
	overlay.draw.connect(_draw_overlay)
	get_viewport().size_changed.connect(_layout)
	rig.finished.connect(_finished)
	player.mixer_applied.connect(_track_walk)
	player.animation_started.connect(func(_clip): overlay.queue_redraw())
	_layout()
	if "--inspect-walk" in OS.get_cmdline_user_args():
		show_bones = true
		_select(1)
	else:
		_select(0, true)

func _filter_art(sprite: CanvasItem) -> void:
	var tex: Texture2D = sprite.texture
	if tex == null or tex is ImageTexture:
		return
	if not mip_textures.has(tex):
		var image := tex.get_image()
		if image == null:
			return
		image.generate_mipmaps()
		mip_textures[tex] = ImageTexture.create_from_image(image)
	sprite.texture = mip_textures[tex]

func _layout() -> void:
	screen = get_viewport_rect().size
	ui = minf(screen.x / 1000.0, screen.y / 590.0)
	ui = minf(ui, 1.6)
	var w := screen.x / ui
	var h := screen.y / ui
	rig.scale = Vector2.ONE * ui * minf((h-210.0)/1314.0,(w-100.0)/2220.0)
	rig.position = Vector2(w*0.532,h-142.0)*ui - Vector2(travel * rig.scale.x,0)
	buttons.clear()
	buttons["Bones"] = Rect2(w-272,22,112,36)
	buttons["Hand IK"] = Rect2(w-150,22,122,36)
	var start := w*0.5-458
	buttons["Pause"] = Rect2(start,h-70,52,40)
	for i in CLIPS.size():
		buttons[CLIPS[i]] = Rect2(start+66+i*103,h-70,97,40)
	buttons["Auto"] = Rect2(start+595,h-70,98,40)
	buttons["Speed"] = Rect2(start+707,h-70,105,40)
	buttons["Restart"] = Rect2(start+826,h-70,90,40)
	bar=Rect2(start,h-102,818,18)
	queue_redraw()
	overlay.queue_redraw()

func _select(index: int, auto := false) -> void:
	dragging = false
	scrub = false
	held = false
	cycle = auto
	selected = index
	previous_time = 0.0
	travel_start = travel
	phase_start = ground_phase
	walked_loops = 0
	walk_progress = 0.0
	cycle_index = REEL.find(index)
	rig.play(CLIPS[index],RATES[rate_index])

# Follow the first step into a tracking view. Boots and floor marks move
# together in screen space even when playback is paused or scrubbed.
func _track_walk() -> void:
	if player.current_animation_length <= 0.0:
		return
	var progress := player.current_animation_position / player.current_animation_length
	if selected == 1:
		if not held and not dragging and progress + 0.5 < walk_progress:
			walked_loops += 1
		walk_progress = progress
		var distance: float = (walked_loops + progress * rig.pose_weight()) * rig.WALK_STRIDE
		var span: float = maxf(0.0,rig.WALK_STRIDE * 0.48 - travel_start)
		var u := clampf(distance / maxf(2.0*span,0.01),0.0,1.0)
		travel = travel_start + span * u * (2.0-u)
		ground_phase = phase_start + distance - (travel - travel_start)
	elif selected == 0 and travel_start > 0:
		travel = travel_start * (1.0 - smoothstep(0.0,0.7,progress))
		ground_phase = phase_start + travel_start - travel
		if progress >= 0.7:
			travel_start = 0.0
	else:
		return
	rig.position.x = screen.x * 0.532 - travel * rig.scale.x
	queue_redraw()

func _finished(_clip: String) -> void:
	if cycle:
		_next()
	else:
		selected = 0

func _next() -> void:
	_select(REEL[(cycle_index+1)%REEL.size()],true)

func _process(dt: float) -> void:
	if cycle and not held and not dragging and selected in [0,1]:
		var end := player.current_animation_length
		# Catch wraps even when the next render delta is shorter than the previous.
		if player.current_animation_position + dt*player.speed_scale >= end - 0.00001 or player.current_animation_position < previous_time:
			_next()
	previous_time = player.current_animation_position
	overlay.queue_redraw()

func _pause(value: bool) -> void:
	held = value
	if value:
		player.pause()
	else:
		player.play()

func _seek(frac: float) -> void:
	rig.cancel_blend()
	if not held: _pause(true)
	var duration := player.current_animation_length
	var frame := clampi(roundi(frac * (duration*FPS-1)),0,roundi(duration*FPS)-1)
	player.seek(frame/FPS + 0.00001,true,true)

func _step(direction: int) -> void:
	var last := roundi(player.current_animation_length*FPS)-1
	_seek((floorf(player.current_animation_position*FPS)+direction)/maxf(1,last))

func _activate(action: String) -> void:
	if action in CLIPS:
		_select(CLIPS.find(action))
		return
	match action:
		"Auto":
			if cycle: cycle = false
			else: _select(0,true)
		"Restart": _select(selected,cycle)
		"Pause": _pause(not held)
		"Bones": show_bones = not show_bones
		"Hand IK": ik = not ik
		"Speed":
			rate_index = (rate_index+1)%RATES.size()
			player.speed_scale = RATES[rate_index]

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		cursor = e.position / ui
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			scrub = false
			_release()
			return
		for key in buttons:
			if buttons[key].has_point(cursor):
				_activate(key)
				return
		if bar.grow(6).has_point(cursor):
			scrub = true
		elif ik:
			dragging = true
			wrist_angle = rig.hand.global_rotation
			var upper: Vector2 = rig.forearm.global_position - rig.arm.global_position
			var lower: Vector2 = rig.hand.global_position - rig.forearm.global_position
			bend_side = -1.0 if upper.cross(lower) < 0 else 1.0
			player.pause()
	if e is InputEventMouse:
		if scrub: _seek((cursor.x-bar.position.x)/bar.size.x)
		if dragging: rig.reach(e.position,wrist_angle,bend_side)
	if e is InputEventKey and e.pressed and not e.echo and not dragging:
		match e.keycode:
			KEY_I: _select(0)
			KEY_W: _select(1)
			KEY_A: _select(2)
			KEY_L: _select(3)
			KEY_H: _select(4)
			KEY_SPACE: _activate("Pause")
			KEY_B: _activate("Bones")
			KEY_K: _activate("Hand IK")
			KEY_R: _activate("Restart")
			KEY_TAB: _activate("Auto")
			KEY_S: _activate("Speed")
			KEY_LEFT: _step(-1)
			KEY_RIGHT: _step(1)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		scrub = false
		_release()

func _release() -> void:
	if not dragging: return
	dragging = false
	player.seek(player.current_animation_position,true,true)
	if not held: player.play()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*ui)
	var size := screen/ui
	var ground: float = rig.position.y/ui
	var center := Vector2(size.x/2,ground-650*rig.scale.x/ui)
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var radius := minf(size.x*0.62,size.y*0.83)
	for i in range(110,0,-1):
		draw_circle(center,radius*i/110.0,Color("51455e",0.018),true,-1,true)
	var ring: float = 592*rig.scale.x/ui
	for r in [ring,ring+5.0]:
		draw_arc(center,r,0,TAU,144,Color("ffdda9",0.16),1.0,true)
	for i in 64:
		var n := Vector2.RIGHT.rotated(i*TAU/64)
		draw_line(center+n*(ring+6),center+n*(ring+(14 if i%4==0 else 8)),Color("ffdda9",0.3),1,true)
	draw_line(Vector2(0,ground),Vector2(size.x,ground),Color("dbc4a0",0.16),1)
	var tick: float = rig.WALK_STRIDE * rig.scale.x / (4.0 * ui)
	var offset: float = fposmod(ground_phase * rig.scale.x / ui, tick)
	for index in range(ceili(size.x/tick)):
		var x: float = offset + tick * index
		draw_line(Vector2(x,ground+3),Vector2(x,ground+8),Color("dbc4a0",0.46),1.4,true)
	draw_set_transform(rig.position,0,Vector2(ui,0.115*ui))
	for i in range(12,0,-1):
		draw_circle(Vector2.ZERO,455*rig.scale.x/ui*i/12.0,Color("070713",0.14))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*ui)
	draw_rect(Rect2(0,size.y-121,size.x,121),Color("10101d"))
	draw_line(Vector2(0,size.y-121),Vector2(size.x,size.y-121),Color("39354b"),1)

func _label(pos: Vector2, txt: String, px: int, ink: Color, width := -1.0) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	overlay.draw_string(font,pos,txt,align,width,px,ink)

func _draw_overlay() -> void:
	overlay.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*ui)
	var w := screen.x/ui
	var h := screen.y/ui
	_label(Vector2(29,31),"R I F T F A L L",13,GOLD)
	_label(Vector2(28,63),"Grunt",29,PAPER)
	_label(Vector2(29,86),"Skeleton test    /    %d bones" % rig.skeleton.get_bone_count(),14,MUTED)
	_label(Vector2(w-355,83),"Drag on the stage to pose the hand" if ik else "B   Bones      K   Hand IK      Space   Pause",13,MUTED,345)
	if show_bones or ik:
		if show_bones:
			# Show the short connections between offset joints and the torso.
			var hips: Bone2D = rig.skeleton.get_node("Hips")
			var spine: Bone2D = hips.get_node("Spine")
			for child in [hips.get_node("LegL"), hips.get_node("LegR"), rig.arm, spine.get_node("FarArm")]:
				var start: Vector2 = hips.global_position if child.get_parent() == hips else spine.to_global(Vector2(0,-158))
				overlay.draw_line(start/ui,child.global_position/ui,INK,4,true)
				overlay.draw_line(start/ui,child.global_position/ui,JADE,1.4,true)
		for i in rig.skeleton.get_bone_count():
			var b: Bone2D = rig.skeleton.get_bone(i)
			var active := b in [rig.arm,rig.forearm,rig.hand]
			if not show_bones and not active: continue
			var p := b.global_position/ui
			var q := b.to_global(Vector2.RIGHT.rotated(b.get_bone_angle()) * b.get_length())/ui
			if b.name in [&"LegR",&"LegL",&"ShinL",&"ShinR"]:
				q = b.get_child(0).global_position/ui
			var tint := GOLD if active else JADE
			overlay.draw_line(p,q,INK,5,true)
			overlay.draw_line(p,q,tint,2.2,true)
			overlay.draw_circle(p,4.2,INK,true,-1,true)
			overlay.draw_circle(p,3.3,tint,false,1.6,true)
	if ik:
		overlay.draw_arc(rig.hand.global_position/ui,11,0,TAU,48,GOLD,2,true)
		if dragging:
			overlay.draw_line(rig.hand.global_position/ui,cursor,GOLD,1,true)
			overlay.draw_circle(cursor,4,GOLD)
	for key in buttons:
		var box: Rect2 = buttons[key]
		var active: bool = key==CLIPS[selected] or (key=="Auto" and cycle) or (key=="Hand IK" and ik) or (key=="Bones" and show_bones)
		var bg := GOLD if active else (Color("3a384d") if box.has_point(cursor) else Color("242435"))
		var color := INK if active else PAPER
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.set_corner_radius_all(6)
		overlay.draw_style_box(style,box)
		if key=="Pause":
			var mid := box.get_center()
			if held:
				overlay.draw_colored_polygon([mid+Vector2(-5,-8),mid+Vector2(8,0),mid+Vector2(-5,8)],color)
			else:
				for x in [-5,2]:
					overlay.draw_rect(Rect2(mid.x+x,mid.y-7,3,14),color)
		else:
			var label: String = str(RATES[rate_index])+"x" if key=="Speed" else key
			_label(box.position+Vector2(0,box.size.y/2+5),label,15,color,box.size.x)
	var total := roundi(player.current_animation_length*FPS)
	var frame := clampi(floori(player.current_animation_position*FPS),0,total-1)
	var from := Vector2(bar.position.x,bar.get_center().y)
	var to := from+Vector2(bar.size.x,0)
	var pointer := from.lerp(to,float(frame)/maxi(1,total-1))
	overlay.draw_line(from,to,Color("454459"),3)
	overlay.draw_line(from,pointer,GOLD,3)
	for i in total:
		if i%3!=0 and i!=31 and i!=total-1: continue
		var point := from.lerp(to,float(i)/maxi(total-1,1))
		var contact := selected in [2,3] and i==31
		overlay.draw_line(point-Vector2(0,6 if contact else 3),point+Vector2(0,6 if contact else 3),JADE if contact else MUTED,1)
	overlay.draw_circle(pointer,5.5,GOLD,true,-1,true)
	_label(to+Vector2(18,5),"%02d  /  %02d" % [frame+1,total],15,PAPER)
