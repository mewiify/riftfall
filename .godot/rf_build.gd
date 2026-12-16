extends SceneTree
const DIR := "res://art/enemies/grunt/"
const DEST := DIR + "SkeletonTest/"
const Clips = preload("res://art/enemies/grunt/poses.gd")
const BASE = Clips.CLIPS.Idle[0]
const FLOOR := Vector2(632,1337)
const HIP := Vector2(612,754)
var actor := Node2D.new()
var sk := Skeleton2D.new()
var bones := {}
var sprites := {}
var pivots := {}
var textures := {}

func add(parent: Node, node: Node, title: String):
	node.name = title
	parent.add_child(node)
	node.owner = actor
	return node

func bone(title: String, parent: String, p: Vector2, end: Vector2):
	var b := Bone2D.new()
	add(bones.get(parent,sk), b, title)
	b.set_autocalculate_length_and_angle(false)
	b.position = p - pivots.get(parent,FLOOR)
	b.set_length(p.distance_to(end))
	b.set_bone_angle((end-p).angle())
	b.rest = b.transform
	bones[title] = b
	pivots[title] = p
	return b

func xy(p) -> Vector2:
	return Vector2(p[1],p[2])

func rad(p) -> float:
	return deg_to_rad(p[5])

func _initialize():
	call_deferred("build")

func build():
	actor.name="GruntRig"
	add(actor,sk,"Skeleton2D")
	bone("Hips","",HIP,Vector2(682,754))
	bone("Spine","Hips",HIP,Vector2(634,450))
	bone("Head","Spine",Vector2(634,450),Vector2(634,220))
	bone("Hair","Head",Vector2(635,260),Vector2(740,112))
	bone("Scarf","Spine",Vector2(641,524),Vector2(755,470))
	bone("CapeL","Spine",Vector2(574,565),Vector2(287,954))
	bone("CapeR","Spine",Vector2(726,540),Vector2(1020,983))
	bone("Sash","Spine",Vector2(553,768),Vector2(503,908))
	bone("FarArm","Spine",Vector2(533,611),Vector2(413,889))
	bone("UpperArm","Spine",Vector2(743,600),Vector2(786,731))
	bone("Forearm","UpperArm",Vector2(786,731),Vector2(838,841))
	bone("Hand","Forearm",Vector2(838,841),Vector2(760,927))
	bone("LegR","Hips",Vector2(690,805),Vector2(704,1000))
	bone("LegL","Hips",Vector2(538,805),Vector2(462,1000))
	bone("ShinL","LegL",Vector2(462,1000),Vector2(445,1210))
	bone("ShinR","LegR",Vector2(704,1000),Vector2(798,1210))
	bone("FootL","ShinL",Vector2(445,1210),Vector2(382,1310))
	bone("FootR","ShinR",Vector2(798,1210),Vector2(714,1310))
	var parents := ["CapeL","CapeR","LegR","LegL","FarArm","Spine","Sash","Head","Head","Hair","Scarf","UpperArm","Forearm","Hand","","",""]
	for i in BASE.size():
		var p = BASE[i]
		var part: String = p[0]
		var parent: String = parents[i]
		if i in [2,3]:
			skin(i,parent,part)
			continue
		var sprite := Sprite2D.new()
		add(bones.get(parent,actor),sprite,part if parent=="" else "Art"+part)
		sprite.texture=load(DIR+("Rig/Parts/" if i<14 else "Spells/")+part+".png")
		sprite.position=xy(p)-pivots.get(parent,FLOOR)
		sprite.z_index=i
		sprite.visible=i<14
		sprites[part]=sprite
	textures.Head=sprites.Head.texture
	for n in ["Blink","Smile","Cast","Hit"]:
		textures[n]=load(DIR+"Rig/Faces/"+n+".png")
	var player := AnimationPlayer.new()
	add(actor,player,"AnimationPlayer")
	var lib := AnimationLibrary.new()
	for clip in ["RESET","Idle","Walk","Attack","Lunge","Hit"]:
		var anim := Animation.new()
		anim.resource_name=clip
		anim.step=1.0/FPS
		var count: int = LENGTHS[clip]
		anim.length=count/FPS
		var looped: bool = clip in ["Idle","Walk"]
		if looped:
			anim.loop_mode=Animation.LOOP_LINEAR
		var tracks := {}
		for k in range(count+1):
			var values := sample(clip,k)
			for path in values:
				if not tracks.has(path): tracks[path]=[]
				tracks[path].append(values[path])
		for path in tracks:
			var discrete: bool=path.ends_with(":texture") or path.ends_with(":visible")
			var tid := anim.add_track(Animation.TYPE_VALUE)
			anim.track_set_path(tid,NodePath(path))
			if discrete:
				anim.value_track_set_update_mode(tid,Animation.UPDATE_DISCRETE)
			elif path.begins_with("Skeleton2D/"):
				anim.track_set_interpolation_type(tid,Animation.INTERPOLATION_CUBIC)
				anim.track_set_interpolation_loop_wrap(tid,false)
			var keys: Array = tracks[path]
			for j in keys.size():
				if j>0 and keys[j]==keys[j-1] and (discrete or j==keys.size()-1 or keys[j+1]==keys[j]):
					continue
				anim.track_insert_key(tid,j/FPS,keys[j])
		if clip in ["Attack","Lunge"]:
			var event := anim.add_track(Animation.TYPE_METHOD)
			anim.track_set_path(event,NodePath("."))
			anim.track_insert_key(event,CONTACT/FPS,{"method": &"_contact","args":[clip,tracks["Flash:position"][CONTACT]]})
		lib.add_animation(clip,anim)
	player.add_animation_library("",lib)
	actor.set_script(load(DEST+"grunt_rig.gd"))
	var scene := PackedScene.new()
	assert(scene.pack(actor)==OK)
	var err := ResourceSaver.save(scene,DEST+"GruntRig.tscn")
	print("GruntRig saved ",err)
	actor.free()
	quit(err)

# Bind the original continuous trousers and boots to four overlapping sections.
# Vertices at the waistband follow the torso exactly, including during a lunge.
func skin(i:int, parent:String, part:String):
	var mesh := Polygon2D.new()
	add(actor,mesh,"Art"+part)
	mesh.texture=load(DIR+"Rig/Parts/"+part+".png")
	mesh.z_index=5-i
	if part=="LegL": mesh.self_modulate=Color(0.86,0.85,0.92,1.0)
	mesh.skeleton=mesh.get_path_to(sk)
	var size := mesh.texture.get_size()
	var points := PackedVector2Array()
	var coords := PackedVector2Array()
	var cells := []
	var names := ["Spine",parent,"Shin"+part.right(1),"Foot"+part.right(1)]
	var weights := [PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
	var rows := [0,60,85,110,140,165,190,215,240,265,290,315,340,370,410,435,455,475,495,520,550,size.y]
	for r in rows.size():
		var y:float = rows[r]
		var h:=smoothstep(62.0,172.0,y)
		var knee:=smoothstep(172.0,370.0,y)
		var boot:=smoothstep(414.0,512.0,y)
		for col in 5:
			# Exclude the detached fleck along the inside of the rear trouser.
			var trim:=22.0 if part=="LegR" and y>=165 else 0.0
			var uv:=Vector2(lerpf(trim,size.x,col/4.0),y)
			coords.append(uv)
			var local:=uv
			if part=="LegR":
				# Turn the right toe toward screen left. Reflect about the
				# trouser centreline and keep the boot rigid below the wrap.
				var seam := [108,151,163,178,195,211,228,244,253,257,277,300,321,344,375,392,408,425,430,430,430,430]
				var reflected:=float(seam[r])-uv.x
				var angle:=-0.37*smoothstep(45.0,185.0,y)-0.43*smoothstep(180.0,330.0,y)+0.80*smoothstep(350.0,490.0,y)
				var center:=float(seam[r])*0.5
				local=Vector2(center,y)+Vector2(reflected-center,0).rotated(angle)
			else:
				local.x-=35*smoothstep(75.0,270.0,y)*(1.0-smoothstep(275.0,480.0,y))
			points.append(xy(BASE[i])-size/2.0+local-FLOOR)
			weights[0].append(1-h)
			weights[1].append(h-knee)
			weights[2].append(knee-boot)
			weights[3].append(boot)
			if col>0 and r>0:
				var n:=points.size()-1
				cells.append(PackedInt32Array([n-6,n-5,n,n-1]))
	mesh.polygon=points
	mesh.uv=coords
	mesh.polygons=cells
	for j in names.size():
		mesh.add_bone(sk.get_path_to(bones[names[j]]),weights[j])
	sprites[part]=mesh
const FPS:=60.0
const LENGTHS:={"RESET":1,"Idle":156,"Walk":68,"Attack":84,"Lunge":84,"Hit":46}
const CONTACT:=31
const TIP:=Vector2(319,1212)

func ease_in_out(start:float,end:float,k:float) -> float:
	var u:=clampf((k-start)/(end-start),0.0,1.0)
	return u*u*u*(10+u*(-15+6*u))

func pulse(start:float,peak:float,end:float,k:float)->float:
	return ease_in_out(start,peak,k)-ease_in_out(peak,end,k)

func sample(clip:String,k:int) -> Dictionary:
	var v := {}
	var t := TAU*k/float(LENGTHS[clip])
	var chest := 0.0
	var hips := HIP
	var head := 0.0
	var upper := 0.0
	var lower := 0.0
	var hand := 0.0
	var hair := 0.0
	var far := 0.0
	var left := 0.0
	var right := 0.0
	var sash := 0.0
	var scarf := 0.0
	var face := "Head"
	var step := Vector2.ZERO
	var tilt := 0.0
	if clip=="Idle":
		var breath := (1.0-cos(t))*0.5
		hips+=Vector2(-3,-9)*breath
		chest=-1.2*breath
		head=1.2*sin(t)-0.6*breath
		upper=2.2*sin(t)
		lower=upper+0.7*sin(t)-1.4*breath
		hand=2.6*sin(t)-3.0*breath
		hair=0.5*sin(t)
		far=-2.3*sin(t)
		left=-1.9*sin(t)-2.1*breath
		right=2.0*sin(t)-2.7*breath
		sash=1.3*sin(t)
		scarf=0.8*sin(t)-1.8*breath
		if k>=92 and k<99: face="Blink"
	if clip=="Walk":
		var swing := cos(t-0.11)
		hips+=Vector2(-3.0*sin(t),4.5*(cos(2*t)-1.0)+6.0*sin(2*t))
		chest=-3.6+1.65*sin(t+0.35)
		head=-1.15+1.05*sin(2*t-0.7)
		upper=12.0*swing-3
		lower=12.5*cos(t-0.32)+4
		hand=7.6*cos(t-0.62)+6
		far=-16.0*cos(t+0.11)
		hair=1.55*sin(2*t-1.2)
		left=-7.0+3.6*sin(t-0.8)
		right=-10.0+3.4*sin(2*t-0.8)
		scarf=chest+1.8*sin(2*t-0.4)
		sash=7.0*sin(t-0.6)
	if clip in ["Attack","Lunge"]:
		var lunge:=clip=="Lunge"
		var load_back:=pulse(0,14,32,k)
		var thrust:=pulse(13,32,76,k)
		var lean:=pulse(12,31,71,k)
		var recovery:=pulse(46,65,84,k)
		var coat:=pulse(19,39,79,k)
		hips+=Vector2(32,22)*load_back+Vector2(-82 if lunge else -73,49 if lunge else 53)*thrust+Vector2(8,-5)*recovery
		chest=8.0*load_back-(21.5 if lunge else 16.0)*lean+1.7*recovery
		head=8.0*pulse(2,16,32,k)-(14.0 if lunge else 10.0)*pulse(14,34,69,k)+2.0*recovery
		upper=-34.0*pulse(1,14,32,k)+(82.0 if lunge else 66.0)*pulse(12,32,69,k)+4*recovery
		lower=-27.0*pulse(2,15,32,k)+(107.0 if lunge else 85.0)*pulse(13,33,71,k)+5*recovery
		hand=(12.0 if lunge else -9.0)*pulse(0,13,31,k)+(32.0 if lunge else 39.0)*pulse(14,33,72,k)+6*recovery
		far=19.0*load_back-18.0*thrust+3.0*recovery
		hair=2.6*pulse(13,27,42,k)-1.6*pulse(33,48,64,k)
		left=8.0*load_back-11.0*coat+2.8*recovery
		right=10.0*load_back-21.0*coat+3.4*recovery
		sash=9.0*load_back-24.0*coat+6.0*recovery
		scarf=chest+3.0*lean-3.5*coat
		step=Vector2((-126.0 if lunge else -105.0)*(ease_in_out(10,31,k)-ease_in_out(44,74,k)),-49.0*pulse(10,20,31,k)-44.0*pulse(44,58,74,k))
		tilt=6.0*pulse(11,22,31,k)-5.0*pulse(45,57,73,k)
		if k>=21 and k<48: face="Cast"
	if clip=="Hit":
		var recoil:=pulse(0,12,41,k)
		var absorb:=pulse(7,18,43,k)
		var bounce:=pulse(21,32,46,k)
		hips+=Vector2(37,19)*recoil+Vector2(-8,10)*absorb
		chest=13*recoil-3.0*bounce
		head=22*pulse(1,14,36,k)-4.0*bounce
		upper=-20.0*pulse(2,15,39,k)+4*bounce
		lower=-13.0*absorb+3*bounce
		hand=-6.0*absorb+2*bounce
		far=17.0*absorb
		scarf=10.0*recoil-2.0*bounce
		hair=-3.0*recoil+3.0*absorb
		left=11.0*absorb-2.0*bounce
		right=12.0*absorb-4.0*bounce
		sash=-12*recoil+8*absorb
		if k>=3 and k<28: face="Hit"
	var angles := {"Spine":chest,"Head":head-chest,"Hair":hair,"Scarf":scarf-chest,"CapeL":left-chest,"CapeR":right-chest,"Sash":sash-chest,"FarArm":far-chest,"UpperArm":upper-chest,"Forearm":lower-upper,"Hand":hand-lower}
	for n in angles:
		v[str(actor.get_path_to(bones[n]))+":rotation"]=deg_to_rad(angles[n])
	v["Skeleton2D/Hips:position"]=hips-FLOOR
	for side in ["L","R"]:
		var front:bool=side=="L"
		var shift:=step if front else Vector2.ZERO
		var roll:=deg_to_rad(tilt) if front else 0.0
		if clip=="Walk":
			# Half a cycle apart. Ground moves right in local space for a
			# character travelling left. The airborne foot passes to the left.
			var phase:=fposmod(t/TAU+0.02+(0.0 if front else 0.5),1.0)
			var air:=clampf((phase-0.54)/0.46,0.0,1.0)
			var lift:=pow(sin(PI*air),2)
			var stride:=300.0/0.54
			var dx:=stride*(phase-0.27-smoothstep(0.0,1.0,air))
			var center:=445.0+0.25*stride if front else 798.0-0.25*stride
			var ankle:Vector2=pivots["Foot"+side]
			shift=Vector2(center+dx-ankle.x,-70.0*lift)
			roll=deg_to_rad(-14.0*sin(2.0*PI*air)*lift)
		leg_pose(v,side,hips,shift,roll)
	v[str(actor.get_path_to(sprites.Head))+":texture"]=textures[face]
	var wrist:Vector2=hips+(pivots.UpperArm-HIP).rotated(deg_to_rad(chest))+(pivots.Forearm-pivots.UpperArm).rotated(deg_to_rad(upper))+(pivots.Hand-pivots.Forearm).rotated(deg_to_rad(lower))
	var tip:Vector2=wrist+(TIP-pivots.Hand).rotated(deg_to_rad(hand))
	for i in [14,15,16]:
		var s: Sprite2D=sprites[BASE[i][0]]
		var prefix := str(s.name)+":"
		var active:bool=(clip=="Attack" and i!=15) or (clip=="Lunge" and i!=14)
		var weight:=pulse(28 if i==16 else 24,CONTACT,40 if i==16 else 45,k) if active else 0.0
		var pos:=tip
		var size:=Vector2.ONE
		var angle:=0.0
		if i==16:
			size=Vector2.ONE*(65.0+155.0*weight)
			angle=k*0.055
		else:
			var fx=Clips.CLIPS["Attack" if i==14 else "Lunge"][7]
			angle=deg_to_rad(hand-(39.0 if i==14 else 32.0))
			pos+=(xy(fx[i])-xy(fx[16])).rotated(angle)
			size=Vector2(fx[i][3],fx[i][4])
		v[prefix+"visible"]=weight>0.001
		v[prefix+"modulate"]=Color(1,1,1,weight*0.91)
		v[prefix+"position"]=pos-FLOOR if active and k>=22 and k<=46 else xy(BASE[i])-FLOOR
		v[prefix+"rotation"]=angle if active and k>=22 and k<=46 else 0.0
		v[prefix+"scale"]=size/s.texture.get_size() if active and k>=22 and k<=46 else Vector2.ONE
	return v

func leg_pose(v:Dictionary,side:String,hips:Vector2,shift:Vector2,roll:float):
	var thigh: String="Leg"+side
	var shin: String="Shin"+side
	var shoe: String="Foot"+side
	var a:Vector2=pivots[thigh]
	var b:Vector2=pivots[shin]
	var c:Vector2=pivots[shoe]
	var top:=hips+a-HIP
	var ankle:=c+shift
	# The positive perpendicular points left in Godot screen coordinates.
	# Solve on that side of the hip-to-ankle line even at full extension.
	var line:=ankle-top
	var length:=line.length()
	var along:=(length*length+(b-a).length_squared()-(c-b).length_squared())/(2.0*length)
	var forward:=Vector2(-line.y,line.x).normalized()
	var bend2:=(b-a).length_squared()-along*along
	var minimum:=18.0*18.0
	var rest:=pow((c-a).normalized().cross(b-a),2)
	var excess:=bend2-minimum-40000.0/(rest-minimum)
	var bend:=sqrt(minimum+0.5*(excess+sqrt(excess*excess+160000.0)))
	var knee:=top+line.normalized()*along+forward*bend
	var thigh_angle:float=(b-a).angle_to(knee-top)
	var shin_angle:float=(c-b).angle_to(ankle-knee)
	var path:="Skeleton2D/Hips/"+thigh
	v[path+":rotation"]=thigh_angle
	path+="/"+shin
	v[path+":position"]=(knee-top).rotated(-thigh_angle)
	v[path+":rotation"]=shin_angle-thigh_angle
	path+="/"+shoe
	v[path+":position"]=(ankle-knee).rotated(-shin_angle)
	v[path+":rotation"]=roll-shin_angle
