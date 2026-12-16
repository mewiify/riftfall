extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var view := SubViewport.new()
	view.size=Vector2i(1440,900)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("687187"))
	var i:=0
	for pair in [["Idle",0],["Walk",0],["Walk",6],["Walk",12],["Walk",18],["Attack",4],["Attack",7],["Lunge",7],["Hit",3]]:
		var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
		view.add_child(rig)
		rig.position=Vector2(267+(i%3)*480,281+int(i/3)*300)
		rig.scale=Vector2.ONE*0.20
		rig.play(pair[0])
		rig.player.pause()
		rig.player.seek(pair[1]/24.0+0.0001,true)
		i+=1
	await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	print(img.save_png("res://.godot/rf_render.png"))
	quit()
