extends Node3D

const MODELS = [preload("res://records/capsule_1.glb"),preload("res://records/capsule_2.glb")]
var lods = []
var wheels = []
var flags = []
var from = Vector2(-14.05,-23.5)
var to = Vector2(-14.05,-3.48)
var at = Vector2(-14.05,-18.4)
var outbound = true
var wait = 0.
var spin = 0.
var blocked = 0.

func _ready():
    for scene in MODELS:
        var body = scene.instantiate()
        add_child(body)
        lods.append(body)
        for wheel in body.find_children("Runner_Wheel*","Node3D",true,false):
            wheels.append(wheel)
        var flag = body.find_child("Runner_Flag",true,false)
        if flag: flags.append(flag)
    position = Vector3(at.x,.027,at.y)

func advance(dt, people, camera):
    var target = to if outbound else from
    var next = at.move_toward(target,dt*1.13)
    var occupied = people.nodes.values().any(func(n): return people.point(n).distance_squared_to(next)<.61)
    if not occupied:
        for w in people.walkers:
            if w.at.distance_squared_to(next)<.61:
                occupied = true
                break
    if wait > 0:
        wait -= dt
    elif occupied:
        blocked += dt
        if blocked > 1.4:
            outbound = not outbound
            blocked = 0.
    else:
        blocked = 0.
        spin += at.distance_to(next)*8.7
        at = next
        if at.distance_squared_to(target)<.002:
            outbound = not outbound
            wait = 2.5
    position = Vector3(at.x,.027,at.y)
    rotation.y = lerp_angle(rotation.y,0. if outbound else PI,1.-exp(-dt*4.))
    for wheel in wheels: wheel.rotation.x = spin
    for flag in flags: flag.rotation.x = -.94 if wait > .2 else 0.
    var close = position.distance_squared_to(camera.position)<32.*32.
    lods[0].visible = close
    lods[1].visible = not close
