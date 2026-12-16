extends SceneTree
func _initialize() -> void:
    call_deferred("test")
func test() -> void:
    var g = load("res://art/heroes/frost_knight/FrostKnight.tscn").instantiate()
    root.add_child(g)
    g.set_process(false)
    var hits := []
    g.impact.connect(func(n,p): hits.append([n,p.x]))
    for r in [1,2,3]:
        for n in ["Attack","GlacierCut","IceArmor","Hit"]:
            var start := hits.size()
            g.play(n,r)
            if g.get_child_count()!=17:
                quit(7)
                return
            for i in 150:
                g._process(1.0/60)
                if g.clip=="Idle":break
            if g.clip!="Idle" or hits.size()!=start+(0 if n=="Hit" else 1) or g.get_node("Flash").visible:
                quit(3)
                return
    g.attack()
    g._process(0.2)
    g.hit(2)
    g._process(0.4)
    if hits.size()!=9 or g.clip!="Idle":
        quit(4)
        return
    for h in hits:
        if h[1] < (50 if h[0]=="IceArmor" else 650):
            quit(5)
            return
    print("PASS ",hits, " layers ",g.get_child_count())
    g.queue_free()
    quit(0)
