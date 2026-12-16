extends Node2D
const NAMES := ["Idle", "Attack", "Lunge", "Hit"]
var rate := 1.0
var auto_cycle := true
var index := 0
var timer := 0.0

func _ready() -> void:
    _layout()
    get_viewport().size_changed.connect(_layout)

func _layout() -> void:
    var size := get_viewport_rect().size
    $Grunt.position = size * Vector2(0.59, 0.88)
    $Grunt.scale = Vector2.ONE * minf(size.x / 2220.0, size.y / 1730.0)

func _process(dt: float) -> void:
    if auto_cycle:
        timer += dt * rate
        if timer >= [2.0, 1.75, 1.75, 1.0][index]:
            timer = 0
            index = (index + 1) % 4
            $Grunt.play(NAMES[index], rate)

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_1, KEY_2, KEY_3:
                rate = float(event.keycode - KEY_1 + 1)
                $Grunt.speed_scale = rate
            KEY_SPACE, KEY_A, KEY_L, KEY_H, KEY_I:
                auto_cycle = false
                $Grunt.play({KEY_SPACE:"Attack", KEY_A:"Attack", KEY_L:"Lunge", KEY_H:"Hit", KEY_I:"Idle"}[event.keycode], rate)
            KEY_R:
                auto_cycle = true
                timer = 0
                index = 0
                $Grunt.play("Idle", rate)
