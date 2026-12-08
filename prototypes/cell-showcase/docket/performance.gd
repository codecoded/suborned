extends RefCounted
## One clock drives bodies, props and ownership, including a backward frame step.
const Performer=preload("res://docket/performer.gd")
const Set=preload("res://docket/fixtures.gd")
const Turn=preload("res://docket/turn.gd")
const FIXER=preload("res://assets/fixer.glb")
const CLERK=preload("res://assets/c6.glb")
const WORKER=preload("res://assets/workers_d5.glb")
const CLERK_AT=Vector3(-2.72,0,-.424)
const PORTER_AT=Vector3(-1.82,0,-.18)
const DRIVER_AT=Vector3(2.10,0,-.21)
const PHONE_AT=Vector3(2.28,0,-.05)
const PORTER_OUT=Vector3(-1.83,0,-.14)
const FILE_AT=Vector3(-2.735,.966,-.026)
const CLERK_EDGE=Vector3(.070,.001,-.110)
const COURIER_EDGE=Vector3(.152,.001,.048)
const SUPPORT_EDGE=Vector3(.126,.001,.106)
const DRIVER_EDGE=Vector3(-.151,.001,.028)
const OFFER=Vector3(-2.325,1.166,.073)
const DELIVERY=Vector3(1.765,1.164,.175)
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
var footwork

func _init(root,props):
    set=props
    fixer=Performer.new(root,FIXER,"Fixer")
    clerk=Performer.new(root,CLERK,"Kjersti")
    porter=Performer.new(root,WORKER,"Cyril")
    # Cyril keeps his free hand outside the dispatch satchel at his hip.
    porter.arms.hip_clearance.Left=.125
    driver=Performer.new(root,WORKER,"Lukac")
    footwork=Turn.new(driver)
    for surface in driver.model.find_children("*","MeshInstance3D",true,false):
        var livery=surface.mesh.surface_get_material(0).duplicate()
        livery.albedo_texture=preload("res://docket/driver.jpg")
        surface.set_surface_override_material(0,livery)
    bag=set.node(porter.model,"Dispatch satchel")
    set.box(bag,Vector3.ZERO,Vector3(.265,.193,.084),"walnut")
    set.box(bag,Vector3(0,.047,-.046),Vector3(.246,.084,.015),"oxblood")
    set.box(bag,Vector3(0,.008,-.058),Vector3(.030,.030,.012),"gold")
    for x in [-.082,.082]:
        set.box(bag,Vector3(x,.099,.042),Vector3(.031,.068,.019),"bronze")

# Ramp up/down in metres, with a constant walking speed in between. Stride and
# position sample this same integral, so replay and scrubbing have identical feet.
func travel(t):
    var s=clampf(t-8.40,0.,3.52)
    var ramp=.38
    var total=3.52
    var d=s-ramp*.5
    if s<ramp: d=s*s/(2.*ramp)
    elif s>total-ramp: d=total-ramp-pow(total-s,2.)/(2.*ramp)
    return d/(total-ramp)*(1.32-PORTER_OUT.x)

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
    var give=envelope(t,4.64,5.79,6.52,7.23)
    clerk.turn_bone("Spine",Vector3.RIGHT,.15*envelope(t,2.04,2.71,6.57,7.21)+.31*give)
    var agreement=envelope(t,1.67,1.89,1.94,2.22)*.25
    clerk.look(-.76*(1.-smoothstep(1.9,2.60,t))+.67*smoothstep(4.73,5.61,t),agreement+.46*envelope(t,2.05,2.72,4.57,5.37))
    var dist=travel(t)
    var walk_time=(.17+dist/1.37)*porter.player.get_animation("walk").length
    porter.blend_clip(t+.29,"walk",walk_time,envelope(t,8.30,8.92,11.53,12.10))
    footwork.apply(porter,PORTER_AT,PORTER_OUT,-.59,1.66,(t-7.20)/1.42,Vector3(dist,0,.033*dist),1.-smoothstep(8.46,8.83,t))
    porter.look(-.76*(1.-smoothstep(6.9,7.9,t)),.26*envelope(t,5.0,5.6,7.2,7.85)+.20*envelope(t,12.0,12.8,14.1,15.0))
    bag.global_transform=porter.skin_frame("Hips")*Transform3D(Basis(Vector3.UP,-.13),Vector3(-.028,1.004,-.244))
    driver.sample("idle",t+.17)
    footwork.apply(driver,DRIVER_AT,PHONE_AT,-1.17,.39,(t-15.13)/1.66,Vector3.ZERO,1.)
    driver.look(.24*(1.-smoothstep(9.8,10.8,t))+.36*envelope(t,14.80,15.33,15.83,16.62),
        .40*envelope(t,13.,14.18,16.31,17.06)+.21*envelope(t,16.55,17.12,17.56,18.20))

func pose_at(pos:Vector3,degrees:Vector3) -> Transform3D:
    return Transform3D(Basis.from_euler(degrees*(PI/180.)),pos)

# An owner keeps the same edge in their fingers while presenting, carrying or
# reading the file. Turn the board around that edge, as a person actually would.
func turn_sheet(frame:Transform3D, degrees:float, pivot:Vector3) -> Transform3D:
    var contact=frame*pivot
    frame.basis=frame.basis*Basis(Vector3.UP,deg_to_rad(degrees))
    frame.origin=contact-frame.basis*pivot
    return frame

func paper_pose(t:float) -> Transform3D:
    var on_table=pose_at(FILE_AT,Vector3.ZERO)
    var presented=pose_at(Vector3.ZERO,Vector3(12.,-8.,5.))
    presented.basis=presented.basis*Basis(Vector3.UP,deg_to_rad(79.))
    presented.origin=OFFER-presented.basis*CLERK_EDGE
    var delivered=pose_at(DELIVERY,Vector3(-4.,177.,-3.))
    var carry=pose_at(Vector3.ZERO,Vector3(8.,55.,-18.))
    carry.origin=Vector3(-.247,1.14,.296)-carry.basis*COURIER_EDGE
    var carried=porter.model.global_transform*carry
    carried.origin.y+=(porter.joint("Hips").y-.946)*.85
    var reading=driver.model.global_transform*pose_at(Vector3(.038,1.25,.34),Vector3(26.,172.,-5.))
    reading=turn_sheet(reading,49.,DRIVER_EDGE)
    var stowed=pose_at(Vector3.ZERO,Vector3(50.,-110.,-6.))
    stowed.origin=Vector3(.23,1.15,.205)-stowed.basis*DRIVER_EDGE
    var lowered=driver.model.global_transform*stowed
    var frame=on_table.interpolate_with(presented,smoothstep(4.97,5.98,t))
    var draw_in=smoothstep(6.54,7.56,t)
    frame=frame.interpolate_with(carried,draw_in)
    frame.origin+=porter.model.global_basis*Vector3(-.037,.014,.12)*sin(PI*draw_in)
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
    var pen_home=pose_at(Set.PEN_HOME,Vector3(0.,0.,8.))
    var writing_pose=pose_at(writing,Vector3(-18.,0.,20.))
    var lift=envelope(t,2.22,2.58,4.56,4.92)
    var pen_frame=pen_home.interpolate_with(writing_pose,lift)
    pen_frame.origin.y+=.069*(sin(PI*smoothstep(2.22,2.58,t))+sin(PI*smoothstep(4.56,4.92,t)))
    set.pen.global_transform=pen_frame
    for i in n: set.strokes[i].visible=f>i+.05
    var grip=pen_frame*Vector3(0,Set.PEN_GRIP,0)
    var posture=pen_frame.basis*clerk.hand_basis("Right",Vector3(.16,-.72,.68),Vector3(.97,.10,-.05))
    clerk.hand("Right",grip,posture,"Pen",envelope(t,2.01,2.22,4.92,5.10),envelope(t,1.65,2.19,5.04,5.80),0.,Vector3(-.026,.14,.012),null,pen_frame.basis.y)

func exchange(t):
    set.paper.global_transform=paper_pose(t)
    var f=set.paper.global_basis
    var left=set.paper.to_global(DRIVER_EDGE)
    var right=set.paper.to_global(COURIER_EDGE)
    var near=set.paper.to_global(CLERK_EDGE)
    var pin=set.paper.to_global(Vector3(.068,.016,-.076))
    var k=smoothstep(4.49,4.96,t)
    # Rest the open index pad on the page from above before turning the
    # thumb up to grip the edge. The two gestures use different palm normals.
    var press=clerk.hand_basis("Left",Vector3(-.32,-.35,.89),Vector3(-.80,-.43,-.12))
    var direction=-f.x*.30+f.z
    var edge=clerk.hand_basis("Left",direction,f.y)
    var lift=pin.lerp(near,k)+Vector3.UP*sin(k*PI)*.046
    clerk.hand("Left",lift,press.slerp(edge,k),"Paper",envelope(t,4.71,4.96,6.48,6.71),
        envelope(t,2.08,2.74,6.67,7.32),1.-k,Vector3(.042,.105,.032))
    var porter_dir=-f.x+f.z*.55
    var giving=porter.hand_basis("Right",porter_dir,f.y)
    porter.hand("Right",right,giving,"Paper",envelope(t,5.99,6.38,13.94,14.16),envelope(t,5.48,6.21,14.11,14.76),0.,porter.model.global_basis*Vector3(-.060,.082,.095),set.paper)
    var taking=driver.hand_basis("Left",f.x-f.z*.17,f.y)
    driver.hand("Left",left,taking,"Paper",smoothstep(13.33,13.82,t),smoothstep(12.84,13.66,t))
    holder="desk" if t<4.97 else ("clerk" if t<FIRST else ("porter" if t<SECOND else "driver"))
    contact_error=0.
    if absf(t-FIRST)<.095:
        contact_error=maxf(clerk.grips.Left.distance_to(near),porter.grips.Right.distance_to(right))
    if absf(t-SECOND)<.095:
        contact_error=maxf(driver.grips.Left.distance_to(left),porter.grips.Right.distance_to(right))

func call_records(t):
    var rest=pose_at(Set.PHONE_REST,Vector3.ZERO)
    var head=driver.solver.bones.Head
    var head_rest=driver.rig.get_bone_global_rest(head)
    var skull=driver.rig.global_transform*driver.solver.pose(driver.rig,"Head")*head_rest.affine_inverse()
    var at_ear=skull*Vector3(-.108,1.622,.037)
    var at_call=Transform3D.IDENTITY
    # Position the earpiece against the ear and the mouthpiece towards the chin.
    var ear_axis=(skull.basis*Vector3(-.22,.51,-.83)).normalized()
    var outer=skull.basis*Vector3(-1,0,0)
    at_call.basis=Basis(ear_axis,outer,ear_axis.cross(outer)).orthonormalized()
    at_call.origin=at_ear-at_call.basis*Set.EAR_PAD
    var lift=smoothstep(17.47,18.40,t)
    var handset=rest.interpolate_with(at_call,lift)
    handset.origin+=driver.model.global_basis*Vector3(-.075,.025,.06)*sin(PI*lift)
    set.receiver.global_transform=handset
    # The right hand steadies the near corner while reading, releases it, then
    # reaches for the telephone. These two contacts never compete on one wrist.
    if t<16.36:
        var f=set.paper.global_basis
        var corner=set.paper.to_global(SUPPORT_EDGE)
        driver.hand("Right",corner,driver.hand_basis("Right",-f.x*.55-f.z*.8,f.y),"Paper",
            envelope(t,14.65,14.99,15.68,15.96),envelope(t,14.33,14.86,15.79,16.36))
        phone_gap=0.
        set.set_cord(false)
        return
    var grip=handset*Vector3(-.008,.020,0.)
    var n=(handset.basis.z*.86+handset.basis.y*.51).normalized()
    var approach=handset.basis*Vector3(-.30,-.81,.42)
    driver.hand("Right",grip,driver.hand_basis("Right",approach.slide(n),n),"Phone",smoothstep(17.12,17.46,t),smoothstep(16.48,17.39,t),0.,Vector3(0,.19,-.04),null,handset.basis.x)
    phone_gap=driver.grips.Right.distance_to(grip) if t>=17.45 else 0.
    set.set_cord(t>=18.54)

func show(t):
    actors(t)
    for actor in [clerk,porter,driver,fixer]: actor.arms.prepare(actor,t)
    write_signature(t)
    exchange(t)
    call_records(t)
    for actor in [clerk,porter,driver,fixer]: actor.arms.finish(actor)
