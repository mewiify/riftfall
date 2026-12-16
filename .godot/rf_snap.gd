extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var stage=load("res://art/enemies/grunt/SkeletonTest/GruntTest.tscn").instantiate()
	root.add_child(stage)
	stage._select(0)
	await process_frame
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/rf_stage.png"))
	stage._select(2)
	stage._seek(31.0/83)
	stage.show_bones=true
	stage.ik=true
	await process_frame
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/rf_pause.png"))
	quit()
