extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	root.size=Vector2i(1152,648)
	var main=load("res://main.tscn").instantiate()
	root.add_child(main)
	var stage = main.get_node("GruntTest")
	var rig = stage.rig
	var p:AnimationPlayer=stage.player
	var prev:={}
	var prevname:=""
	print(stage.screen,rig.scale)
	var peaks:={}
	var max_step:=0.0
	for k in 502:
		await process_frame
		var name1:=str(p.assigned_animation)
		var d:=0.0
		for j in rig.skeleton.get_bone_count():
			var b=rig.skeleton.get_bone(j)
			if j in prev:
				d=maxf(d,prev[j].distance_to(b.global_position))
			prev[j]=b.global_position
		if prevname!=name1:
			print(k," ",prevname," -> ",name1," max joint change ",d," px")
			max_step=maxf(d,max_step)
		peaks[name1]=maxf(peaks.get(name1,0.0),d)
		prevname=name1
	print("Peak per frame at 1x ",peaks)
	print("Largest joint displacement at a transition: ",max_step)
	quit()
