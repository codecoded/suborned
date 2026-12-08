extends Node3D

const Set=preload("res://docket/fixtures.gd")
const Relay=preload("res://docket/performance.gd")
const STAGE=preload("res://docket/dispatch.json")
var set=Set.new()
var cast
var camera=Camera3D.new()
var elapsed=0.
var playing=false
var speed=1.
var view="squad"
var countdown=0.
var host
var callback

func _ready():
    get_viewport().msaa_3d=Viewport.MSAA_2X
    daylight()
    set.fit_station(self)
    cast=Relay.new(self,set)
    add_child(camera)
    camera.near=.12
    camera.far=90.
    camera.fov=STAGE.data.lens.fov
    camera.current=true
    pose()
    if "--docket-test" in OS.get_cmdline_user_args(): call_deferred("check")
    elif OS.has_feature("web"):
        host=JavaScriptBridge.get_interface("window")
        callback=JavaScriptBridge.create_callback(receive)
        host.showcaseCommand=callback
        host.stageOnline()

func daylight():
    var world=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#a8bfd0")
    env.fog_enabled=true
    env.fog_mode=Environment.FOG_MODE_DEPTH
    env.fog_depth_begin=18.
    env.fog_depth_end=69.
    env.fog_density=.58
    env.fog_light_color=Color("#b7cad4")
    env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.tonemap_white=3.8
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#cedae6")
    env.ambient_light_energy=.53
    world.environment=env
    add_child(world)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-50.,-33.,0.)
    sun.light_color=Color("#ffecd8")
    sun.light_energy=.76
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=30.
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
    add_child(sun)

func pose():
    cast.show(elapsed)
    var opening=STAGE.data.opening
    var target=Vector3(-.25,.86,0.)
    var dist=float(opening.distance)
    var angle=float(opening.pitch)
    var yaw=float(opening.yaw)
    if view=="close":
        var start=Vector3(-2.93,.99,.005)
        var end=Vector3(2.02,1.08,0.)
        target=start.lerp(end,smoothstep(7.45,13.12,elapsed))
        dist=lerpf(4.35,4.7,sin(PI*smoothstep(7.45,13.12,elapsed)))
        # Move in on the hands, then give the driver room for both footsteps.
        var signing=cast.envelope(elapsed,2.03,2.85,6.60,7.28)
        var exchange=cast.envelope(elapsed,12.08,13.14,14.41,15.09)
        var call=smoothstep(17.46,18.52,elapsed)
        target.y+=.10*signing+.13*exchange+.26*call
        dist-=.80*signing+.86*exchange+.84*call
        angle=25.
        yaw=lerpf(6.,-24.,smoothstep(7.45,13.12,elapsed))
    elif view=="hands":
        # Keep the elbow, cuff and prop together. Follow the file during travel
        # and ease over to the driver's receiver after he has released the page.
        var page=set.paper.global_position
        var writing=cast.envelope(elapsed,1.55,2.23,4.73,5.40)
        var phone=smoothstep(16.30,17.40,elapsed)
        target=page.lerp(set.pen.global_position,writing*.38).lerp(set.receiver.global_position,phone)
        target.y+=.075
        var walking=cast.envelope(elapsed,7.,8.6,11.65,13.1)
        dist=1.12+.23*walking
        angle=lerpf(31.,14.,phone)
        yaw=lerpf(-13.,-34.,smoothstep(7.4,12.8,elapsed))
    var pitch=deg_to_rad(angle)
    var heading=deg_to_rad(yaw)
    camera.position=target+dist*Vector3(sin(heading)*cos(pitch),sin(pitch),cos(heading)*cos(pitch))
    camera.look_at(target)

func receive(args):
    if args.size()!=1: return
    var cmd=JSON.parse_string(str(args[0]))
    if not cmd is Dictionary: return
    if cmd.has("close"): view="close" if cmd.close else "squad"
    if cmd.get("camera","") in ["squad","close","hands"]: view=cmd.camera
    if cmd.has("time"): elapsed=clampf(float(cmd.time),0.,Relay.LENGTH)
    if cmd.has("rate"): speed=clampf(float(cmd.rate),.25,2.)
    if cmd.has("play"):
        if cmd.play and elapsed>=Relay.LENGTH and not cmd.has("time"): elapsed=0.
        playing=bool(cmd.play)
    pose()
    report()

func report():
    if host: host.stageTick(elapsed,Relay.LENGTH,playing,elapsed>=Relay.LENGTH,elapsed,"docket",0)

func _process(dt):
    if not playing: return
    elapsed=minf(Relay.LENGTH,elapsed+dt*speed)
    if elapsed>=Relay.LENGTH: playing=false
    pose()
    countdown-=dt
    if countdown<=0. or not playing:
        countdown=.07
        report()

func check():
    var fail=[]
    var hands=0.
    var phone=0.
    var max_step=0.
    var skin=preload("res://docket/contact_check.gd").new()
    for person in [cast.clerk,cast.porter,cast.driver]: skin.bind(person)
    var last=Vector3.ZERO
    var snapshots={}
    var owners=[]
    var wrists=preload("res://docket/wrist_check.gd").new()
    for frame in roundi(Relay.LENGTH*60.)+1:
        elapsed=frame/60.
        pose()
        wrists.measure(elapsed,cast,set)
        if frame%2: continue
        var i=frame/2
        hands=maxf(hands,cast.contact_error)
        phone=maxf(phone,cast.phone_gap)
        skin.measure(elapsed,cast,set)
        if owners.is_empty() or owners.back()!=cast.holder: owners.append(cast.holder)
        if i>0: max_step=maxf(max_step,last.distance_to(set.paper.position))
        last=set.paper.position
        if i%30==0:
            snapshots[i]=[set.paper.transform,set.receiver.transform,cast.porter.joint("RightHand")]
    if owners!=["desk","clerk","porter","driver"]: fail.append("Docket ownership "+str(owners))
    if hands>.032: fail.append("Hands miss docket at transfer by "+str(hands))
    skin.finish(fail)
    wrists.finish(fail)
    for point in [Relay.FILE_AT,Set.PHONE_REST]:
        if not has_countertop(point): fail.append("Missing counter surface beneath "+str(point))
    if phone>.04: fail.append("Driver hand misses receiver by "+str(phone))
    if max_step>.10: fail.append("Docket jumped "+str(max_step))
    if not set.strokes.all(func(n):return n.visible): fail.append("Missing signature")
    var held_to_ear=set.receiver.to_global(Set.EAR_PAD)
    var b=cast.driver.solver.bones.Head
    var skull=cast.driver.rig.global_transform*cast.driver.solver.pose(cast.driver.rig,"Head")*cast.driver.rig.get_bone_global_rest(b).affine_inverse()
    if held_to_ear.distance_to(skull*Vector3(-.103,1.622,.037))>.012: fail.append("Earpiece misses right ear")
    var mouthpiece=set.receiver.to_global(Vector3(-Set.EAR_PAD.x,Set.EAR_PAD.y,0))
    if mouthpiece.distance_to(skull*Vector3(-.035,1.554,.152))>.09: fail.append("Mouthpiece points away from the mouth")
    var keys=snapshots.keys()
    keys.reverse()
    for i in keys:
        elapsed=i/30.
        pose()
        if not set.paper.transform.is_equal_approx(snapshots[i][0]) or not set.receiver.transform.is_equal_approx(snapshots[i][1]) or not cast.porter.joint("RightHand").is_equal_approx(snapshots[i][2]):
            fail.append("Backward seek at "+str(elapsed))
    if set.strokes.any(func(n):return n.visible): fail.append("Signature visible before signing")
    if fail.is_empty(): print("DOCKET PASS · two handoffs, pen, handset, rewind · max visible pad error ",skin.worst_pad," m, max elbow step ",skin.max_elbow_step," m, planted drift ",skin.plant_drift," m, boot lifts ",skin.peak_lift," m")
    else: printerr(fail)
    get_tree().quit(0 if fail.is_empty() else 1)

func has_countertop(point:Vector3) -> bool:
    var faces=set.built.get_node("Set walnut").mesh.get_faces()
    for i in range(0,faces.size(),3):
        var a=faces[i]
        var b=faces[i+1]
        var c=faces[i+2]
        if absf(a.y-.9525)<.001 and absf(b.y-a.y)<.001 and absf(c.y-a.y)<.001:
            if Geometry2D.point_is_inside_triangle(Vector2(point.x,point.z),Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)):
                return true
    return false
