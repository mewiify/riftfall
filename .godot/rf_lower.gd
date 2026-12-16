extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var view:=SubViewport.new()
	view.size=Vector2i(1350,1040)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("474358"))
	var i:=0
	for pair in [["Idle",0],["Walk",10],["Walk",19],["Walk",34],["Walk",51],["Lunge",31]]:
		var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
		view.add_child(rig)
		rig.position=Vector2(226+(i%3)*450,482+int(i/3)*520)
		rig.scale=Vector2.ONE*0.69
		rig.play(pair[0])
		rig.cancel_blend()
		rig.player.pause()
		rig.player.seek(pair[1]/60.0+0.0001,true,true)
		for part in ["CapeL","CapeR","ArtGrip","Forearm","ArtHead","Hair","ArtBack","UpperArm","Scarf","FarArm","Sweep","Flash","Streak"]: rig.find_child(part).hide()
		i+=1
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	print(view.get_texture().get_image().save_png("res://.godot/rf_review.png"))
	quit()
