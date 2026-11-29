extends Node3D

const Module = preload("res://roadkit/road_module.tscn")
const Fleet = preload("res://roadkit/traffic.gd")
var traffic = Fleet.new()
var cam = Camera3D.new()
var clock = 0.
var materials
var focus = Vector3(-27,0,0)
var heading = .38
var distance = 47.
var drag = false

func _ready():
    var parts = [["tram_junction",0,0,0],["tram_stop",-27,0,0],["stud_crossing",0,-30,0],["straight_13",0,21,0],
        ["tram_track",-45,0,0],["tram_track",21,0,0],["tram_track",33,0,0],["boarding_bay",-66,0,0],["junction_four",54,0,0],
        ["junction_four",0,-60,0],["junction_four",54,-60,0],["stud_crossing",54,-30,0],
        ["straight_12",21,-60,PI*.5],["straight_12",33,-60,PI*.5]]
    for part in parts:
        var n=Module.instantiate()
        n.piece=part[0]
        n.position=Vector3(part[1],0,part[2])
        n.rotation.y=part[3]
        add_child(n)
        materials=n.finishes
    var plane=CSGBox3D.new()
    plane.size=Vector3(310,.12,200)
    plane.position.y=-.22
    var material=StandardMaterial3D.new()
    material.albedo_color=Color("#b9b6a4")
    plane.material=material
    add_child(plane)
    var env=WorldEnvironment.new()
    var sky=Environment.new()
    sky.background_mode=Environment.BG_COLOR
    sky.background_color=Color("#accbd7")
    sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    sky.ambient_light_color=Color("#d3e0dc")
    sky.ambient_light_energy=.67
    env.environment=sky
    add_child(env)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-39,-36,0)
    sun.shadow_enabled=true
    add_child(sun)
    add_child(cam)
    cam.current=true
    var network=preload("res://roadkit/modules/workshop_lane.json").data
    traffic.setup(self,network,network.crossings)
    var signpost=Label.new()
    signpost.text="Harbour road workshop   ·   Drag to orbit   ·   Scroll to zoom   ·   Arrow keys to pan"
    signpost.position=Vector2(16,14)
    signpost.add_theme_constant_override("outline_size",4)
    add_child(signpost)

func _process(dt):
    clock+=dt
    traffic.advance(dt,clock,null,cam.position)
    materials.hardware.set_shader_parameter("crossing_walk",traffic.walk_signal)
    var motion=Input.get_vector("ui_left","ui_right","ui_up","ui_down").rotated(-heading)
    focus+=Vector3(motion.x,0,motion.y)*dt*distance*.65
    cam.position=focus+Vector3(sin(heading)*.79,.61,cos(heading)*.79)*distance
    cam.look_at(focus)

func _unhandled_input(event):
    if event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_LEFT: drag=event.pressed
        if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP: distance=maxf(9.,distance*.89)
        if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN: distance=minf(135.,distance/.89)
    elif event is InputEventMouseMotion and drag: heading-=event.relative.x*.007
