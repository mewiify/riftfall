extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
	root.add_child(rig)
	var p=rig.player
	var foot=rig.find_child("FootR")
	for clip in ["Idle","Walk","Attack","Lunge","Hit"]:
		rig.play(clip)
		var prev:=Vector2.ZERO
		var last:=Vector2.ZERO
		var peak:=0.0
		var accel:=0.0
		var low:=-500.0
		var low_at:=0
		var fpeak:=0.0
		var prevx=0.0
		var foot_max:=0.0
		var head=rig.find_child("Head")
		var hpeak:=0.0
		var when:=0
		for i in range(roundi(60*p.current_animation_length)):
			var pt:Vector2=rig.hand.to_global(Vector2(-519,371))
			if pt.y>low: low=pt.y;low_at=i
			if i>0:
				var vel:=pt-prev
				if peak<vel.length(): peak=vel.length();when=i
				if i>1: accel=maxf(accel,(vel-last).length())
				last=vel
				hpeak=maxf(hpeak,absf(head.global_position.x-prevx))
			prevx=head.global_position.x
			if clip!="Walk": foot_max=maxf(foot_max,foot.global_position.distance_to(Vector2(166,-127)))
			prev=pt
			p.advance(1.0/60)
		print(clip, " low at ",low_at," height ",-low," tip V ",peak," at ",when," tip A ",accel," head Vx ",hpeak," rear drift ",foot_max)
	quit()
