extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var view:=SubViewport.new()
	view.size=Vector2i(1520,1240)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("474358"))
	var i:=0
	for pair in [["Walk",0],["Walk",17],["Walk",34],["Walk",51],["Attack",14],["Attack",22],["Attack",27],["Attack",31],["Lunge",17],["Lunge",24],["Lunge",32],["Lunge",48],["Hit",11],["Hit",18],["Hit",33],["Idle",26]]:
		var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
		view.add_child(rig)
		rig.position=Vector2(211+(i%4)*380,295+int(i/4)*310)
		rig.scale=Vector2.ONE*0.205
		rig.play(pair[0])
		rig.cancel_blend()
		rig.player.pause()
		rig.player.seek(pair[1]/60.0+0.0001,true,true)
		i+=1
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	print(view.get_texture().get_image().save_png("res://.godot/rf_review.png"))
	quit()
