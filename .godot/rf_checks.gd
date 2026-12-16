extends SceneTree
var count := 0
var issues := 0
var hits := []
var seen := []
func _initialize():
	call_deferred("go")
func check(ok: bool, explanation: String):
	count+=1
	if not ok:
		issues+=1
		print("FAIL ",explanation)
func go():
	var main=load("res://main.tscn").instantiate()
	root.add_child(main)
	var stage = main.get_node("GruntTest")
	var rig = stage.rig
	var p: AnimationPlayer = stage.player
	rig.impact.connect(func(n,point): hits.append([n,point]))
	check(rig.skeleton.get_bone_count()==14,"bone count")
	for b in rig.skeleton.get_bone_count():
		var bone = rig.skeleton.get_bone(b)
		check(bone.rest.is_equal_approx(bone.transform),"rest "+bone.name)
	for clip in stage.CLIPS:
		var anim=p.get_animation(clip)
		for i in anim.get_track_count():
			check(rig.has_node(NodePath(anim.track_get_path(i).get_concatenated_names())),"track "+str(anim.track_get_path(i)))
		stage._activate(clip)
		var total=roundi(anim.length*24)
		for i in total:
			stage._seek(i/float(total-1))
			check(p.assigned_animation==clip,"wrong clip")
			for j in rig.skeleton.get_bone_count():
				var b=rig.skeleton.get_bone(j)
				check(b.global_transform.is_finite(),clip+str(i)+b.name)
		stage._step(-1)
		check(floori(p.current_animation_position*24)==total-2,"single frame")
	check(hits.size()==0,"seek emitted events")
	for rate in stage.RATES:
		stage.rate_index = stage.RATES.find(rate)
		for clip in ["Attack","Lunge","Hit"]:
			hits.clear()
			stage._activate(clip)
			for i in range(700):
				p.advance(1.0/60)
				if p.assigned_animation=="Idle": break
			await process_frame
			await process_frame
			check(hits.size()==(0 if clip=="Hit" else 1),clip+" event "+str(rate)+" "+str(hits))
			check(p.assigned_animation=="Idle","idle "+clip)
			if hits.size()>0:
				check(hits[0][0]==clip,"signal clip")
				var expected := Vector2(-931.06,-597.11) if clip=="Attack" else Vector2(-975.65,-656.33)
				check(hits[0][1].distance_to(expected)<0.05,"impact position")
				print(clip," ",rate," impact ",hits[0][1])
	stage._select(0)
	stage._seek(0.0)
	var before: Vector2 = rig.hand.global_position
	stage._activate("Hand IK")
	var e=InputEventMouseButton.new()
	e.position=before
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	stage._input(e)
	check(before.distance_to(rig.hand.global_position)<0.1,"IK starts with no jump")
	var m=InputEventMouseMotion.new()
	m.position=rig.arm.global_position+Vector2(-150,180)*rig.scale.x
	stage._input(m)
	check(m.position.distance_to(rig.hand.global_position)<0.1,"IK reaches target")
	e.pressed=false
	stage._input(e)
	check(before.distance_to(rig.hand.global_position)<0.1,"IK restores pose")
	stage._activate("Pause")
	check(p.is_playing(),"unpause")
	stage.rate_index=4
	stage._select(0,true)
	for i in 205:
		if not seen.has(p.assigned_animation): seen.append(p.assigned_animation)
		await process_frame
	print("Auto cycle ",seen)
	check(seen.size()==5,"auto")
	print(count," checks, ",issues," failures")
	quit(issues)
