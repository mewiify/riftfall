extends Node2D
## Foot-anchored hero. Impact signals are visual cues. The game owns combat.
signal impact(clip: String, local_point: Vector2)
signal finished(clip: String)
const Poses = preload("poses.gd")
const FPS := 24.0
const ORIGIN := Vector2(805, 1337)
const FACES := {
    "Head": preload("Rig/Parts/Head.png"),
    "Blink": preload("Rig/Faces/Blink.png"),
    "Smile": preload("Rig/Faces/Smile.png"),
    "Cast": preload("Rig/Faces/Cast.png"),
    "Hit": preload("Rig/Faces/Hit.png")
}
@export_range(0.1, 3.0, 0.1) var speed_scale := 1.0
var clip := "Idle"
var elapsed := 0.0
var sample_index := -1
const CUES := {"Attack": 7, "GlacierCut": 12, "IceArmor": 10}
var _layers: Array[Sprite2D] = []

func _ready() -> void:
    for item in Poses.CLIPS.Idle[0]:
        _layers.append(get_node(item[0]) as Sprite2D)
    play("Idle", speed_scale)

func play(move: String, speed := 1.0) -> void:
    assert(Poses.CLIPS.has(move))
    clip = move
    elapsed = 0.0
    speed_scale = clampf(speed, 0.1, 3.0)
    _pose(0)

func attack(speed := 1.0) -> void:
    play("Attack", speed)

func glacier_cut(speed := 1.0) -> void:
    play("GlacierCut", speed)

func ice_armor(speed := 1.0) -> void:
    play("IceArmor", speed)

func hit(speed := 1.0) -> void:
    play("Hit", speed)

func _pose(frame: int) -> void:
    sample_index = frame
    var pose: Array = Poses.CLIPS[clip][frame]
    for i in _layers.size():
        var view := _layers[i]
        var p: Array = pose[i]
        if view == $Head:
            view.texture = FACES[p[0]]
        view.visible = p[3] > 0
        view.position = Vector2(p[1], p[2]) - ORIGIN
        view.rotation_degrees = p[5]
        if view.visible:
            view.scale = Vector2(p[3], p[4]) / view.texture.get_size()

func _process(dt: float) -> void:
    var prev := elapsed
    elapsed += dt * FPS * speed_scale
    var count: int = Poses.CLIPS[clip].size()
    var cue := int(CUES.get(clip, -1))
    if prev < cue and elapsed >= cue:
        var move := clip
        _pose(cue)
        impact.emit(move, $Flash.position)
        if clip != move or elapsed == 0.0:
            return
        # Preserve the contact drawing when a fast update crossed multiple frames.
        if elapsed < count:
            return
    if elapsed >= count:
        if clip != "Idle":
            var ended := clip
            play("Idle", speed_scale)
            finished.emit(ended)
            return
        elapsed = fmod(elapsed, float(count))
    var next := int(elapsed)
    if next != sample_index:
        _pose(next)
