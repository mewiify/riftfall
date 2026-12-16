extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var view := SubViewport.new()
	view.size=Vector2i(1500,1120)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("81aaa0"))
	var i:=0
	for pair in [["Attack",14],["Lunge",31],["Attack",31],["Hit",13]]:
		var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
		view.add_child(rig)
		rig.position=Vector2(315+(i%2)*750,559+int(i/2)*560)
		rig.scale=Vector2.ONE*0.55
		rig.play(pair[0])
		rig.player.pause()
		rig.player.seek(pair[1]/60.0+0.0001,true)
		for item in [rig.get_node("Sweep"),rig.get_node("Flash"),rig.get_node("Streak"),rig.find_child("ArtCapeR"),rig.find_child("ArtCapeL")]: item.hide()
		i+=1
	await process_frame
	await RenderingServer.frame_post_draw
	var img=view.get_texture().get_image()
	print(img.save_png("res://.godot/rf_detail.png"))
	quit()
