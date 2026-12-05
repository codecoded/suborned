extends RefCounted

const Operator = preload("res://records/records_operator.gd")
# In the cabinet's metre frame. Both the mesh pivot and grip are on the original Unity door.
const HINGE := Vector3(-.592,0,.337)
const LATCH := Vector3(.210,.804,.380)
const CONTROLS := [Vector3(.045,1.108,.278), Vector3(.025,.873,.277), Vector3(.045,.624,.278)]
const VERBS := {"hold":0,"restore":0,"lamps_off":1,"lamps_on":1,"work_order":2}
const ANGLE := -2.28
var progress := 0.
var angle := 0.
var circuit := 0
var flashing := 0.
var lamp_test := 0.
var pending_verb := ""
var contact_time := 0.
var positions := Vector3.ZERO
var setting := Vector3.ZERO
var elapsed := 0.
var operator: Operator
var body: Node3D
var finish: ShaderMaterial
var racks: Array[MeshInstance3D]=[]

func configure(casting: Node3D, surface: ShaderMaterial, near_end: float):
    body=casting
    finish=surface
    for name in ["RelayNear","RelayPlay"]:
        var rack=body.get_node(name) as MeshInstance3D
        rack.material_override=finish
        rack.visible=false
        racks.append(rack)
    # Use the casting's LOD origin on both pairs, including in oblique approaches.
    var bounds=racks[0].get_aabb().merge(racks[1].get_aabb()).merge(body.get_node("ControlNear").custom_aabb)
    for rack in racks: rack.custom_aabb=bounds
    racks[0].visibility_range_end=near_end
    racks[1].visibility_range_begin=near_end

func command(verb: String):
    if VERBS.has(verb) and pending_verb=="":
        pending_verb=verb
        circuit=VERBS[verb]
        contact_time=0.
        flashing=0.

func set_switches(held: bool, lamps: bool, patrol: bool):
    setting=Vector3(float(held),float(lamps),float(patrol))
    if progress==0.:
        positions=setting
        finish.set_shader_parameter("switches",positions)

func dismiss():
    pending_verb=""
    flashing=0.
    lamp_test=0.

func reset():
    progress=0.
    angle=0.
    dismiss()
    circuit=0
    if operator: operator.active=false
    if body:
        finish.set_shader_parameter("door_angle",0.)
        finish.set_shader_parameter("receipt",Vector3.ZERO)
        positions=setting
        finish.set_shader_parameter("switches",positions)
        for rack in racks: rack.hide()

func advance(g,dt: float):
    var attending=g.speaker=="cabinet" and g.active==2
    if not attending and progress==0.: return
    var tech=g.people.nodes["2"] as Node3D
    var here=body.to_local(tech.global_position)
    var at_panel=here.distance_squared_to(Vector3(0,0,1.))<1.8 and g.people.on_ground("2") and not g.people.aims.has("2")
    attending=attending and at_panel
    if progress==0. and not attending: return
    if not operator:
        var rig=tech.find_children("*","Skeleton3D",true,false)[0]
        operator=Operator.new()
        rig.add_child(operator)
    elapsed+=dt
    var previous=progress
    progress=move_toward(progress,1. if attending else 0.,dt/(1.55 if attending else 1.05))
    if attending and previous<.40 and progress>=.40: lamp_test=1.1
    angle=ANGLE*smoothstep(.19,.91,progress)
    finish.set_shader_parameter("door_angle",angle)
    for rack in racks: rack.visible=absf(angle)>.008
    if progress==0.:
        reset()
        return
    var near_rack=smoothstep(.62,.99,progress)
    if at_panel:
        # Approach from the latch side and move in behind the swept leaf after it clears.
        var stance=Vector3(.29,here.y,.94).lerp(Vector3(-.06,here.y,.84),near_rack)
        if not attending: stance=Vector3(.29,here.y,1.07)
        var step=here.move_toward(stance,dt*(1.65 if attending else 2.05))
        tech.global_position=body.to_global(step)
        tech.rotation.y=lerp_angle(tech.rotation.y,body.rotation.y+PI,1.-exp(-14.*dt))
    operator.active=at_panel
    operator.influence=smoothstep(0.,.22,progress) if attending else near_rack
    var row=CONTROLS[circuit]
    # Follow the grip through the first part of the swing, then let the spring carry it to its stop.
    var grip=HINGE+(LATCH-HINGE).rotated(Vector3.UP,maxf(angle,-.68))
    var operating=smoothstep(.40,.91,progress)
    var right=row+Vector3(.023*sin(elapsed*2.8),.022*cos(elapsed*2.8),.004)
    var brace=Vector3(-.526,1.08-.17*circuit,.316)
    var desired_right=body.to_global(grip.lerp(right,operating))
    var desired_left=body.to_global(Vector3(.095,1.06,.79).lerp(brace,near_rack))
    var smooth=1. if progress<=dt/1.55+.001 else 1.-exp(-10.*dt)
    operator.right_contact=operator.right_contact.lerp(desired_right,smooth)
    operator.left_contact=operator.left_contact.lerp(desired_left,smooth)
    operator.right_direction=body.global_transform.basis*Vector3(.03,-.66,-.75)
    operator.left_direction=body.global_transform.basis*Vector3(-.23,-.64,-.73)
    operator.crouch=lerpf(operator.crouch,lerpf(.25,.14+.16*circuit,operating),smooth)
    operator.lean=lerpf(.34,.40,near_rack)
    operator.twist=.18*sin(elapsed*(5.8 if flashing>0. else 2.8))
    if pending_verb!="" and attending and progress>=.98 and operator.right_contact.distance_to(desired_right)<.046:
        contact_time+=dt
        if contact_time>=.23:
            var verb=pending_verb
            pending_verb=""
            if g.mission.act("cabinet",verb,2):
                g.sound.cue("camera_click",desired_right,.64)
                g.sync_access()
                flashing=1.85
            else: g.ui.talk("cabinet")
    if positions!=setting:
        positions=positions.move_toward(setting,dt*3.8)
        finish.set_shader_parameter("switches",positions)
    if attending and progress>=.90: flashing=maxf(0.,flashing-dt)
    var pulse=Vector3.ZERO
    if lamp_test>0.:
        lamp_test=maxf(0.,lamp_test-dt)
        for row_index in 3:
            var t=(1.1-lamp_test)-row_index*.30
            if t>0. and t<.36: pulse[row_index]=sin(PI*t/.36)
    if flashing>0. and attending and progress>=.82:
        pulse[circuit]=smoothstep(0.,.54,sin((1.85-flashing)*TAU*1.65))*minf(1.,flashing*6.)
    finish.set_shader_parameter("receipt",pulse)
