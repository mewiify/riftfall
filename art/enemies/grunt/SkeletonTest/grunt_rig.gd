extends Node2D
## Grunt's experimental rig. All clips are editable in the Animation panel.
signal impact(clip: String, local_point: Vector2)
signal finished(clip: String)

# Local distance travelled left per Walk loop. The stance occupies 54% of it.
const WALK_STRIDE := 300.0 / 0.54

@onready var player: AnimationPlayer = $AnimationPlayer
@onready var skeleton: Skeleton2D = $Skeleton2D
@onready var arm: Bone2D = $Skeleton2D/Hips/Spine/UpperArm
@onready var forearm: Bone2D = $Skeleton2D/Hips/Spine/UpperArm/Forearm
@onready var hand: Bone2D = $Skeleton2D/Hips/Spine/UpperArm/Forearm/Hand
var alternate := false
var _from: Array[Transform2D] = []
var _fade_time := 0.0

func _ready() -> void:
	player.animation_finished.connect(_on_end)
	player.mixer_applied.connect(_blend_pose)
	play("Idle")

func play(clip: String, speed := 1.0) -> void:
	if not player.has_animation(clip):
		return
	# Blend only the visible pose. A cancelled clip must never send a late impact.
	cancel_blend()
	if player.assigned_animation != &"":
		for i in skeleton.get_bone_count():
			_from.append(skeleton.get_bone(i).transform)
		_fade_time = 0.09 if clip == "Hit" else (0.24 if clip == "Walk" else 0.18)
	player.stop(true)
	player.speed_scale = speed
	player.play(clip)
	player.advance(0.0)

func cancel_blend() -> void:
	_from.clear()

func pose_weight() -> float:
	if _from.is_empty():
		return 1.0
	return smoothstep(0.0, _fade_time, player.current_animation_position)

func _blend_pose() -> void:
	if _from.is_empty():
		return
	var weight := pose_weight()
	if weight >= 1.0:
		cancel_blend()
		return
	for i in _from.size():
		var bone := skeleton.get_bone(i)
		bone.transform = _from[i].interpolate_with(bone.transform, weight)

func attack(speed := 1.0) -> void:
	play("Lunge" if alternate else "Attack", speed)
	alternate = not alternate

func hit(speed := 1.0) -> void:
	play("Hit", speed)

func _on_end(clip: StringName) -> void:
	play("Idle", player.speed_scale)
	finished.emit(String(clip))

func _contact(clip: String, contact_position: Vector2) -> void:
	# A deferred callback may run after the player has advanced past the flash.
	impact.emit(clip, contact_position)

## Two-link IK in the spine's local space. Both segment lengths and the wrist
## orientation are preserved. Limit flexion to keep the painted joins covered.
func reach(target_global: Vector2, hand_angle: float, bend_side := 1.0) -> void:
	var delta_local: Vector2 = arm.get_parent().to_local(target_global) - arm.position
	var a := forearm.position.length()
	var b := hand.position.length()
	var bend := acos(clampf((delta_local.length_squared() - a*a - b*b) / (2.0*a*b), -1.0, 1.0))
	bend = clampf(bend, 0.01, deg_to_rad(104.0)) * bend_side
	var heading := delta_local.angle() if delta_local.length() > 1.0 else arm.rotation + forearm.position.angle()
	var direction := heading - atan2(b * sin(bend), a + b * cos(bend))
	arm.rotation = direction - forearm.position.angle()
	forearm.rotation = bend + forearm.position.angle() - hand.position.angle()
	hand.global_rotation = hand_angle
