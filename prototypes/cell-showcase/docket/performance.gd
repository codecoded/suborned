extends RefCounted
## One clock drives bodies, props and ownership, including a backward frame step.
const Performer=preload("res://docket/performer.gd")
const Set=preload("res://docket/fixtures.gd")
const FIXER=preload("res://assets/fixer.glb")
const CLERK=preload("res://assets/c6.glb")
const WORKER=preload("res://assets/workers_d5.glb")
const CLERK_AT=Vector3(-2.75,0,-.30)
const PORTER_AT=Vector3(-1.91,0,.10)
const DRIVER_AT=Vector3(2.19,0,-.035)
const FILE_AT=Vector3(-2.84,.966,.115)
const OFFER=Vector3(-2.326,1.168,-.008)
const DELIVERY=Vector3(1.775,1.156,.072)
const FIRST=6.42
const SECOND=13.88
const LENGTH=21.5
var clerk
var porter
var driver
var fixer
var set
var bag:Node3D
var holder="desk"
var contact_error=0.
var phone_gap=0.
var signed_amount=0.

func _init(root,props):
    set=props
    fixer=Performer.new(root,FIXER,"Fixer")
    clerk=Performer.new(root,CLERK,"Kjersti")
    porter=Performer.new(root,WORKER,"Cyril")
    driver=Performer.new(root,WORKER,"Lukac")
    for surface in driver.model.find_children("*","MeshInstance3D",true,false):
        var livery=surface.mesh.surface_get_material(0).duplicate()
        livery.albedo_texture=preload("res://docket/driver.jpg")
        surface.set_surface_override_material(0,livery)
    bag=set.node(porter.model,"Dispatch satchel")
    set.box(bag,Vector3(.175,-.016,0),Vector3(.095,.24,.257),"walnut",Vector3(.07,0,-.10))
    set.box(bag,Vector3(.222,.043,0),Vector3(.023,.095,.233),"oxblood",Vector3(.07,0,-.10))
    set.box(bag,Vector3(.236,.013,.015),Vector3(.012,.031,.041),"gold")
    set.line(bag,Vector3(-.118,.401,.077),Vector3(.166,.061,.124),.019,"bronze")
    set.line(bag,Vector3(-.118,.401,-.07),Vector3(.166,.061,-.111),.018,"bronze")

# Ramp up/down in metres, with a constant walking speed in between. Stride and
# position sample this same integral, so replay and scrubbing have identical feet.
func travel(t):
    var s=clampf(t-8.40,0.,3.52)
    var ramp=.38
    var total=3.52
    var d=s-ramp*.5
    if s<ramp: d=s*s/(2.*ramp)
    elif s>total-ramp: d=total-ramp-pow(total-s,2.)/(2.*ramp)
    return d/(total-ramp)*(1.32-PORTER_AT.x)

func envelope(t,a,b,c,d):
    return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func actors(t):
    fixer.model.position=Vector3(-3.59,0,.76)
    fixer.model.rotation.y=2.42-.24*smoothstep(2.5,4.,t)
    # Finish the single request at its natural end, then let the clerk answer.
    var ask=fixer.player.get_animation("persuade").length
    fixer.blend_clip(t+.35,"persuade",t-.45,envelope(t,.42,.64,.30+ask,.46+ask))
    clerk.model.position=CLERK_AT
    clerk.model.rotation.y=.14+.36*smoothstep(4.82,5.57,t)
    clerk.sample("idle",t+.85)
    var agreement=envelope(t,1.67,1.89,1.94,2.22)*.25
    clerk.look(-.76*(1.-smoothstep(1.9,2.60,t))+.67*smoothstep(4.73,5.61,t),agreement+.46*envelope(t,2.05,2.72,4.57,5.37))
    var dist=travel(t)
    porter.model.position=PORTER_AT+Vector3.RIGHT*dist
    porter.model.rotation.y=lerpf(-1.36,1.55,smoothstep(7.56,8.72,t))
    var walk_time=(.17+dist/1.37)*porter.player.get_animation("walk").length
    porter.blend_clip(t+.29,"walk",walk_time,envelope(t,8.30,8.92,11.53,12.10))
    porter.look(.23*envelope(t,2.1,2.9,4.5,5.3),.26*envelope(t,5.0,5.6,7.2,7.85)+.20*envelope(t,12.0,12.8,14.1,15.0))
    bag.position=porter.model.to_local(porter.joint("Hips"))+Vector3(0,.055,0)
    driver.model.position=DRIVER_AT
    driver.model.rotation.y=-1.05+1.58*smoothstep(15.32,17.02,t)
    driver.sample("idle",t+.17)
    driver.look(.26*(1.-smoothstep(9.8,10.8,t)),.44*envelope(t,13.,14.18,16.5,17.30))

func pose_at(pos:Vector3,degrees:Vector3) -> Transform3D:
    return Transform3D(Basis.from_euler(degrees*(PI/180.)),pos)

func paper_pose(t:float) -> Transform3D:
    var on_table=pose_at(FILE_AT,Vector3.ZERO)
    var presented=pose_at(OFFER,Vector3(13.,-8.,-3.))
    var delivered=pose_at(DELIVERY,Vector3(-18.,174.,-4.))
    var carried=porter.model.global_transform*pose_at(Vector3(-.221,1.025,.058),Vector3(-13.,-9.,76.))
    carried.origin.y+=(porter.joint("Hips").y-.946)*.85
    var reading=driver.model.global_transform*pose_at(Vector3(.105,1.222,.265),Vector3(-44.,-7.,5.))
    var lowered=driver.model.global_transform*pose_at(Vector3(.198,1.052,.19),Vector3(-56.,-11.,12.))
    var frame=on_table.interpolate_with(presented,smoothstep(4.97,5.98,t))
    frame=frame.interpolate_with(carried,smoothstep(6.54,7.56,t))
    frame=frame.interpolate_with(delivered,smoothstep(12.02,13.02,t))
    frame=frame.interpolate_with(reading,smoothstep(14.03,14.87,t))
    return frame.interpolate_with(lowered,smoothstep(16.67,17.74,t))

func write_signature(t):
    signed_amount=smoothstep(2.88,4.49,t)
    var n=Set.INK_POINTS.size()-1
    var f=signed_amount*n
    var k=mini(floori(f),n-1)
    var at=Set.INK_POINTS[k].lerp(Set.INK_POINTS[k+1],f-k)
    var writing=FILE_AT+Vector3(at.x,.016,at.y)
    var pen_home=pose_at(Set.PEN_HOME,Vector3(2.,0.,-87.))
    var writing_pose=pose_at(writing,Vector3(-18.,0.,20.))
    var lift=envelope(t,2.22,2.58,4.56,4.92)
    var pen_frame=pen_home.interpolate_with(writing_pose,lift)
    pen_frame.origin.y+=.069*(sin(PI*smoothstep(2.22,2.58,t))+sin(PI*smoothstep(4.56,4.92,t)))
    set.pen.global_transform=pen_frame
    for i in n: set.strokes[i].visible=f>i+.05
    var palm=pen_frame*Vector3(0,.071,.005)
    clerk.hand("Right",palm,Vector3(.08,-.56,.82),envelope(t,1.84,2.21,4.95,5.21))

func exchange(t):
    set.paper.global_transform=paper_pose(t)
    var left=set.paper.to_global(Vector3(-.136,.012,.024))
    var right=set.paper.to_global(Vector3(.137,.012,.018))
    var pin=set.paper.to_global(Vector3(.112,.017,-.099))
    var start_fingers=Vector3(-.05,-.59,.81)
    var k=smoothstep(4.54,4.94,t)
    clerk.hand("Left",pin.lerp(left,k),start_fingers.lerp(Vector3(.74,-.16,.65),k),
        envelope(t,2.11,2.65,6.50,6.98))
    var pdir=porter.model.global_basis*Vector3(.1,-.26,.96)
    var tucked=envelope(t,6.63,7.55,11.98,12.85)
    pdir=pdir.slerp(porter.model.global_basis*Vector3(0,-.96,.24),tucked)
    porter.hand("Right",right,pdir,envelope(t,5.6,6.29,13.97,14.47))
    var ddir=driver.model.global_basis*Vector3(-.08,-.33,.94)
    driver.hand("Left",left,ddir,smoothstep(12.97,13.69,t))
    holder="desk" if t<4.97 else ("clerk" if t<FIRST else ("porter" if t<SECOND else "driver"))
    contact_error=0.
    if absf(t-FIRST)<.095:
        contact_error=maxf(clerk.grips.Left.distance_to(left),porter.grips.Right.distance_to(right))
    if absf(t-SECOND)<.095:
        contact_error=maxf(driver.grips.Left.distance_to(left),porter.grips.Right.distance_to(right))

func call_records(t):
    var rest=pose_at(Set.PHONE_REST,Vector3.ZERO)
    var at_ear=driver.joint("Head")+driver.model.global_basis*Vector3(-.116,.014,.065)
    var at_call=Transform3D.IDENTITY
    # Position the earpiece against the ear and the mouthpiece towards the chin.
    var ear_axis=(driver.model.global_basis*Vector3(.01,.95,-.30)).normalized()
    var outer=driver.model.global_basis*Vector3(-1,0,0)
    at_call.basis=Basis(ear_axis,outer,ear_axis.cross(outer)).orthonormalized()
    at_call.origin=at_ear-at_call.basis*Vector3(.114,-.048,0)
    var lift=smoothstep(17.47,18.40,t)
    var handset=rest.interpolate_with(at_call,lift)
    handset.origin+=driver.model.global_basis*Vector3(-.075,.025,.06)*sin(PI*lift)
    set.receiver.global_transform=handset
    var grip=handset*Vector3(-.016,.030,.006)
    driver.hand("Right",grip,driver.model.global_basis*Vector3(.12,.34,.93),smoothstep(16.60,17.44,t))
    phone_gap=driver.grips.Right.distance_to(grip) if t>=17.45 else 0.
    set.set_cord(t>=18.54)

func show(t):
    actors(t)
    write_signature(t)
    exchange(t)
    call_records(t)
