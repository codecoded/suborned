extends RefCounted

const Feet = preload("res://records/stair_feet.gd")
const Operator = preload("res://records/records_operator.gd")
const Service = preload("res://records/records_service.gd")
const Cabinet = preload("res://records/records_control.glb")
const Finish = preload("res://records/records_control.tres")
const Daylight = preload("res://records/harbour_floor_light.json")
const GAITS = preload("res://records/cell_gaits.json")
const GEAR = preload("res://records/cell_rules.json")

const Props = preload("res://action_props.gd")
var actions = Props.new()
var view: Dictionary
var feet
var cabinet
var op
var enamel
var rig
var boot_ids=[]
var stone=ShaderMaterial.new()

func setup(v, index: int):
    view=v
    rig=v.rig.find_children("*","Skeleton3D",true,false).filter(func(r): return r.find_bone("Hips")>=0)[0]
    for side in ["Left","Right"]: boot_ids.append(rig.find_bone(side+"Foot"))
    for strip in v.flat.get_children(): strip.free()
    stone.shader=preload("res://stage_floor.gdshader")
    stone.set_shader_parameter("paving",preload("res://review_pavers.jpg"))
    var floor_mesh=MeshInstance3D.new()
    floor_mesh.mesh=PlaneMesh.new()
    floor_mesh.mesh.size=Vector2(140,140)
    floor_mesh.material_override=stone
    floor_mesh.position.y=-.006
    v.flat.add_child(floor_mesh)
    for step in v.steps.get_children():
        step.mesh.size.x=2.70
        step.material_override=stone
    var root=v.rig.get_parent()
    var env=root.find_children("*","WorldEnvironment",false,false)[0].environment
    env.fog_enabled=true
    env.fog_mode=Environment.FOG_MODE_DEPTH
    env.fog_depth_begin=7.
    env.fog_depth_end=31.
    env.fog_light_color=Color("#43545e")
    env.fog_light_energy=.83
    env.tonemap_mode=Environment.TONE_MAPPER_REINHARDT
    env.tonemap_exposure=.85
    env.tonemap_white=1.72
    env.ambient_light_color=Color(Daylight.data.sky.color)
    env.ambient_light_energy=Daylight.data.sky.energy
    for light in root.find_children("*","DirectionalLight3D",false,false):
        if light.shadow_enabled:
            light.light_color=Color(Daylight.data.sun.color)
            light.light_energy=Daylight.data.sun.energy
            light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
            light.directional_shadow_max_distance=15.
        else: light.light_energy=.16
    feet=Feet.new()
    feet.actor=v.rig
    feet.active=false
    rig.add_child(feet)
    actions.setup(root,rig,index,v.player,v.camera)
    if index==2:
        cabinet=Cabinet.instantiate()
        v.rig.get_parent().add_child(cabinet)
        cabinet.rotation.y=PI
        cabinet.position=Vector3(-.06,0,.84)
        enamel=Finish.duplicate()
        enamel.set_shader_parameter("door_angle",Service.ANGLE)
        for name in ["ControlNear","RelayNear"]:
            cabinet.get_node(name).material_override=enamel
        for name in ["ControlPlay","RelayPlay"]:
            cabinet.get_node(name).hide()
        cabinet.hide()
        op=Operator.new()
        op.active=false
        rig.add_child(op)

func pose(verb: String, seconds: float, distance: float, fraction: float, props: bool, speed: float):
    var stairs=verb.begins_with("step_")
    var down=verb.begins_with("step_down")
    view.rig.rotation.y=PI if down else 0.
    view.flat.position.y=-2.64 if stairs else 0.
    stone.set_shader_parameter("travel",fposmod(-distance if down else distance,12.))
    stone.set_shader_parameter("left_boot",rig.to_global(rig.get_bone_global_pose(boot_ids[0]).origin))
    stone.set_shader_parameter("right_boot",rig.to_global(rig.get_bone_global_pose(boot_ids[1]).origin))
    view.steps.visible=stairs
    feet.active=stairs
    if stairs:
        var tread=GAITS.data.stairs.tread
        var rise=GAITS.data.stairs.riser
        var slide=fposmod(-distance if down else distance,tread*2.)
        view.steps.position=Vector3(0.,(.5-slide/tread)*rise,.5*tread-slide)
        feet.climbing=not down
        feet.phase=fraction
        # The same 31 review treads and their physical nosings drive the foot
        # modifier even when the viewer pauses or scrubs backwards.
        feet.flight={"foot":Vector2(0.,-15.*tread-slide),"direction":Vector2.DOWN,
            "run":31.*tread,"base":(-15.5-slide/tread)*rise,"rise":31.*rise,"count":31,"first_riser":1.}
    view.leaf.visible=props and verb=="open_door"
    if view.leaf.visible:
        view.leaf.position=Vector3(-1.55*smoothstep(.43,.90,fraction),0,.53)
    if view.receiver:
        view.receiver.held(verb=="receiver")
        if verb=="receiver": view.receiver.follow_hands()
    actions.pose(verb,seconds,fraction,props,speed)
    var equipped=verb in Props.FIRING or verb in Props.COVER or verb.ends_with("_armed") or verb in ["draw","aim"] or (verb=="holster" and seconds<GEAR.data["holster-ticks"]*.1)
    for part in view.gear: part.visible=equipped
    if not cabinet: return
    var working=verb=="work_panel"
    cabinet.visible=working and props
    op.active=working
    if working:
        var beat=TAU*fraction
        op.right_contact=cabinet.to_global(Service.CONTROLS[0]+Vector3(.023*sin(beat),.022*cos(beat),.004))
        op.left_contact=cabinet.to_global(Vector3(-.526,1.08,.316))
        op.right_direction=cabinet.global_basis*Vector3(.03,-.66,-.75)
        op.left_direction=cabinet.global_basis*Vector3(-.23,-.64,-.73)
        op.crouch=.14
        op.lean=.40
        op.twist=.18*sin(beat)
        enamel.set_shader_parameter("receipt",Vector3(.5+.5*cos(seconds*8.),0.,0.))
