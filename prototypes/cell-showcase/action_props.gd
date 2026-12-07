extends RefCounted

const CONTACTS = preload("res://contacts.json")
const CAR = preload("res://review_car.glb")
const CAFE = preload("res://records/cafe_terrace.glb")
const Combat = preload("res://records/combat/presentation.gd")
const CARS = ["enter_car","drive","exit_car"]
const CHAIRS = ["sit_down","seated","stand_up"]
const COVER = ["take_cover","in_cover","leave_cover","low_enter","low_hold","low_leave"]
const FIRING = ["fire","walk_fire","run_fire"]

var stage: Node3D
var skeleton: Skeleton3D
var index: int
var right_hand: int
var car: Node3D
var door: Node3D
var wheel: Node3D
var axles: Array
var chair: MeshInstance3D
var cover: Node3D
var effects
var player: AnimationPlayer
var camera: Camera3D
var shot_sockets = {}
var shot_age = -1.

func setup(parent: Node3D, bones: Skeleton3D, role: int, clips: AnimationPlayer, eye: Camera3D):
    stage=parent
    skeleton=bones
    index=role
    player=clips
    camera=eye
    right_hand=bones.find_bone("RightHand")

func add_car():
    car=CAR.instantiate()
    stage.add_child(car)
    door=car.find_child("DriverDoor",true,false)
    wheel=car.find_child("SteeringWheel",true,false)
    axles=car.find_children("Axle*","Node3D",true,false)

func add_chair():
    var stock=CAFE.instantiate()
    var source=stock.find_child("chair",true,false) as MeshInstance3D
    chair=source.duplicate()
    stage.add_child(chair)
    stock.free()

func slab(parent, at, size, material):
    var node=MeshInstance3D.new()
    var mesh=BoxMesh.new()
    mesh.size=size
    node.mesh=mesh
    node.material_override=material
    node.position=at
    parent.add_child(node)

func add_cover():
    cover=Node3D.new()
    stage.add_child(cover)
    var stone=StandardMaterial3D.new()
    stone.albedo_texture=preload("res://review_pavers.jpg")
    stone.albedo_color=Color("#c2b097")
    stone.roughness=.69
    stone.uv1_triplanar=true
    stone.uv1_scale=Vector3.ONE*.7
    var bronze=StandardMaterial3D.new()
    bronze.albedo_color=Color("#715839")
    bronze.metallic=.54
    bronze.roughness=.37
    var cap=StandardMaterial3D.new()
    cap.albedo_color=Color("#264559")
    cap.metallic=.24
    cap.roughness=.36
    # A narrow end bay lets the reviewer see the turn against the street face.
    slab(cover,Vector3(-.40,.73,-.416),Vector3(1.92,1.46,.30),stone)
    slab(cover,Vector3(-.40,1.463,-.416),Vector3(1.96,.033,.33),bronze)
    slab(cover,Vector3(-.40,1.507,-.416),Vector3(1.99,.064,.35),cap)
    slab(cover,Vector3(-.40,.072,-.416),Vector3(1.94,.14,.32),stone)

func show_fire(verb: String, seconds: float, speed: float):
    if effects: effects.clear()
    shot_age=-1.
    if not verb in FIRING: return
    var phases=[0.] if verb=="fire" else CONTACTS.data.shot_phases
    var onset=-1.
    for phase in phases:
        var event=float(phase)*player.current_animation_length
        if seconds>=event: onset=event
    if onset<0. or seconds-onset>.70: return
    shot_age=seconds-onset
    var key=verb+str(onset)
    if not shot_sockets.has(key):
        # Sample once at the discharge. The plume stays where it was emitted
        # when the wrists recoil, the feet travel, or a reviewer scrubs back.
        player.seek(onset,true)
        player.advance(0.)
        var hand=skeleton.global_transform*skeleton.get_bone_global_pose(right_hand)
        var tip=hand*Combat.TIPS[str(index)]
        shot_sockets[key]=[tip,(tip-hand.origin).normalized()]
        player.seek(seconds,true)
        player.advance(0.)
    if not effects:
        effects=Combat.Bursts.new()
        effects.setup(stage)
    effects.random.seed=17+index*19+roundi(onset*1000.)
    var socket=shot_sockets[key]
    var start=socket[0]-Vector3.BACK*speed*shot_age
    effects.flash(start,socket[1],"carbine" if index==3 else "pistol",camera)
    effects.advance(shot_age)
    effects.batch.paint()

func pose(verb: String, seconds: float, phase: float, fixtures: bool, speed: float):
    if fixtures and verb in CARS and not car: add_car()
    if fixtures and verb in CHAIRS and not chair: add_chair()
    if fixtures and verb in COVER and not cover: add_cover()
    if car:
        car.visible=fixtures and verb in CARS
        if car.visible:
            var open=0.
            if verb!="drive":
                var span=CONTACTS.data.door_enter if verb=="enter_car" else CONTACTS.data.door_exit
                open=smoothstep(span[0],span[1],phase)*(1.-smoothstep(span[2],span[3],phase))
            door.rotation.y=deg_to_rad(float(CONTACTS.data.door_degrees))*open
            var steer=sin(TAU*phase)*float(CONTACTS.data.steer_degrees) if verb=="drive" else 0.
            wheel.rotation.z=deg_to_rad(steer)
            for axle in axles: axle.rotation.x=TAU*8.*phase if verb=="drive" else 0.
    if chair: chair.visible=fixtures and verb in CHAIRS
    if cover:
        cover.visible=fixtures and verb in COVER
        if cover.visible: cover.scale.y=.78 if verb.begins_with("low_") else 1.
    show_fire(verb,seconds,speed)
