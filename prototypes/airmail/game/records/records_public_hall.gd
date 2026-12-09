extends RefCounted

# Fixed service bays and the coffered canopy inside the measured public rooms.
# Ceilings are independent of their jambs so a person can be followed through them.
const B=preload("res://court_builder.gd")
const J=preload("res://records/records_joinery.gd")
const Walls=preload("res://records/records_walls.gd")
const Print=preload("res://records/records_print.gd")
const Teller=preload("res://assets/c1.glb")
var lids=[]
var portal
var rear_cases
var foreground_fittings=[]

func counter(w,h,root,b,y):
    var node=h.group(root,"Curved enquiry screen")
    var screen=B.new(node,h.materials)
    J.glass_counter(w,b,screen,y)
    screen.finish()
    foreground_fittings.append([node,AABB(Vector3(1.04,y+1.12,-10.4),Vector3(2.13,1.35,.81))])

func install(w,h,root,b):
    for side in [-1.,1.]:
        var cheek=h.group(root,"Vestibule lining")
        var lining=B.new(cheek,h.materials)
        var bounds=AABB(Vector3(side*2.69-.046,.75,-9.72),Vector3(.092,3.73,3.21))
        lining.box(bounds.get_center(),bounds.size,"records_wall_paint")
        lining.box(Vector3(side*2.63,4.325,-8.115),Vector3(.095,.078,3.20),"records_ceiling_paint")
        lining.finish()
        foreground_fittings.append([cheek,bounds])
        w.occluders.append([cheek,[bounds]])
    rear_cases=h.group(root,"Ground archive wall")
    var casework=B.new(rear_cases,h.materials)
    archive_wall(w,h,casework,rear_cases)
    archive_fern(w,casework,Vector3(-2.80,3.50,-14.85))
    casework.finish(["walnut"])
    medallion(b,Vector3(0,.762,-8.12))
    portal=h.group(root,"Curved reading room transom")
    var canopy=B.new(portal,h.materials)
    valance(canopy)
    var sign=w.letter(portal,"R E A D I N G   R O O M",Vector3(0,3.978,-9.18),.163,"#ffe6b7")
    sign.visibility_range_end=34.
    for side in [-1.,1.]:
        ceiling_bowl(w,canopy,Vector3(side*1.92,3.77,-9.58),.38)
        var x=side*2.47
        var jamb=h.group(root,"Reading room pilaster")
        var flutes=B.new(jamb,h.materials)
        fluted_jamb(w,flutes,Vector3(x,.75,-9.61),2.99,.28)
        flutes.finish(["records_sand"])
        foreground_fittings.append([jamb,AABB(Vector3(x-.18,.75,-9.79),Vector3(.36,2.99,.36))])
    canopy.finish()
    var ceiling=[
        Rect2(-3.38,-12.43,1.30,2.49),Rect2(2.08,-12.43,1.30,2.49),
        Rect2(-2.08,-12.43,4.16,2.49),Rect2(-2.71,-9.39,5.42,2.81),
    ]
    for i in ceiling.size():
        var r:Rect2=ceiling[i]
        # The vestibule is high enough to see the enamel legend under its coffer.
        var y=4.72 if i!=3 else 4.46
        var section=h.group(root,"Soffit bay "+str(i))
        var fit=B.new(section,h.materials)
        coffer(fit,r,y)
        if i<2: ceiling_bowl(w,fit,Vector3((-1. if i==0 else 1.)*2.73,4.46,-11.65),.47)
        fit.finish()
        lids.append([section,AABB(Vector3(r.position.x,y-.36,r.position.y),Vector3(r.size.x,.51,r.size.y))])
    var teller=Teller.instantiate()
    teller.name="Enquiries attendant"
    root.add_child(teller)
    teller.position=Vector3(2.19,.775,-10.72)
    teller.rotation.y=-.14
    var animation=teller.find_child("AnimationPlayer",true,false)
    if animation and animation.has_animation("idle"):
        animation.play("idle")
        animation.seek(.82,true)

static func ceiling_bowl(w,b,p,diameter):
    w.cylinder(b,p+Vector3.UP*.098,Vector3(diameter*1.18,.09,diameter*1.18),"walnut")
    w.cylinder(b,p+Vector3.UP*.050,Vector3(diameter*1.09,.06,diameter*1.09),"brass")
    var shell=SphereMesh.new()
    shell.radial_segments=24
    shell.rings=6
    w.solid(b,shell,p,Vector3(diameter,diameter*.31,diameter),"lamp")
    w.cylinder(b,p+Vector3.UP*.003,Vector3(diameter*1.025,.024,diameter*1.025),"brass")

static func fluted_jamb(w,b,p,height,diameter):
    # The round shoulders of the portal continue down into a recessed bronze shoe.
    w.cylinder(b,p+Vector3.UP*height*.50,Vector3(diameter,height,diameter),"records_sand")
    for i in 7:
        var angle=PI*i/6.
        var centre=p+Vector3(cos(angle),0,sin(angle))*diameter*.42
        b.beam(centre+Vector3.UP*.14,centre+Vector3.UP*(height-.13),diameter*.13,"records_sand",10)
    for y in [.07,height-.09]:
        w.cylinder(b,p+Vector3.UP*y,Vector3(diameter*1.18,.14,diameter*1.18),"brass")

static func valance(b):
    # The front bows into the foyer. Brass beads share the curved enamel face.
    var span=2.68
    var y=3.94
    for i in 18:
        var x0=lerpf(-span,span,i/18.)
        var x1=lerpf(-span,span,(i+1)/18.)
        var f0=-9.20-.42*pow(absf(x0/span),3.4)
        var f1=-9.20-.42*pow(absf(x1/span),3.4)
        for band in [[-.185,-.148,"brass"],[-.148,.174,"records_blue"],[.174,.208,"brass"],[.208,.263,"walnut"]]:
            b.sheet(Vector3(x0,y+band[0],f0),Vector3(x1,y+band[0],f1),
                Vector3(x1,y+band[1],f1),Vector3(x0,y+band[1],f0),band[2])
        b.sheet(Vector3(x0,y-.185,-10.04),Vector3(x1,y-.185,-10.04),
            Vector3(x1,y-.185,f1),Vector3(x0,y-.185,f0),"walnut")
        b.sheet(Vector3(x0,y+.263,f0),Vector3(x1,y+.263,f1),
            Vector3(x1,y+.263,-10.04),Vector3(x0,y+.263,-10.04),"records_ceiling_paint")
    b.box(Vector3(0,y,-10.04),Vector3(span*2,.435,.045),"walnut")
    for x in [-span,span]: b.box(Vector3(x,y,-9.83),Vector3(.055,.44,.42),"walnut")

static func coffer(b,r,y):
    var c=r.get_center()
    b.box(Vector3(c.x,y+.048,c.y),Vector3(r.size.x,.096,r.size.y),"records_ceiling_paint")
    for side in [-1.,1.]:
        var end_z=c.y+side*(r.size.y*.5-.072)
        var end_x=c.x+side*(r.size.x*.5-.072)
        b.box(Vector3(c.x,y-.074,end_z),Vector3(r.size.x,.15,.144),"walnut")
        b.box(Vector3(end_x,y-.074,c.y),Vector3(.144,.15,r.size.y-.29),"walnut")
        b.box(Vector3(c.x,y-.122,end_z-side*.069),Vector3(r.size.x-.18,.026,.029),"brass")
        b.box(Vector3(end_x-side*.069,y-.122,c.y),Vector3(.029,.026,r.size.y-.26),"brass")

static func medallion(b,centre):
    var up=Vector3.UP
    for i in 48:
        var a=Vector3(cos(TAU*i/48.),0,sin(TAU*i/48.))
        var e=Vector3(cos(TAU*(i+1)/48.),0,sin(TAU*(i+1)/48.))
        for band in [[.0,.39,"records_blue"],[.39,.404,"brass"],[.404,.433,"records_sand"],[.433,.447,"brass"]]:
            if band[0]==0.:
                b.sheet(centre,centre+e*band[1],centre+a*band[1],centre+a*band[1],band[2])
            else:
                b.sheet(centre+a*band[0],centre+e*band[0],centre+e*band[1],centre+a*band[1],band[2])
        if i%4==0:
            var axis=(a+e).normalized()
            var side=axis.cross(up)
            var p=centre+up*.0015
            b.sheet(p+axis*.06+side*.018,p+axis*(.33 if i%12==0 else .23),p+axis*.06-side*.018,p+axis*.06-side*.018,"brass")

static func archive_fern(w,b,p):
    var vessel=CylinderMesh.new()
    vessel.radial_segments=24
    vessel.rings=0
    vessel.top_radius=.194
    vessel.bottom_radius=.132
    vessel.height=.28
    w.solid(b,vessel,p+Vector3.UP*.14,Vector3.ONE,"brass")
    w.cylinder(b,p+Vector3.UP*.277,Vector3(.394,.026,.394),"brass")
    # Nursery's native shoot plate follows the spread of the fronds over the ledge.
    var region=Rect2(518./1024.,6./1024.,500./1024.,392./1024.)
    for i in 7:
        var azimuth=2.40*i
        var front=Vector3(sin(azimuth),0,cos(azimuth))
        var right=Vector3(front.z,0,-front.x)
        var lower=p+front*.065+Vector3.UP*.245
        var tip=p+front*(.35+.08*(i%3))+Vector3.UP*(.74+.07*(i%2))
        b.sheet(lower-right*.17,lower+right*.17,tip+right*.22,tip-right*.22,"archive_fern",region)

static func archive_wall(w,h,b,root):
    # Each bank is recessed into the north wall, beyond the last navigable row.
    # Dark reveals and a projecting pelmet let the case read from the square door.
    b.box(Vector3(0,2.92,-15.22),Vector3(7.89,4.35,.18),"records_wall_paint")
    # The roll runs continuously over the archive head. A separate, papered
    # backboard brings the civic enamel and docket fixtures up to the cabinet face.
    Walls.paper(b,Vector3(0,4.12,-15.122),6.88,1.30,Vector3.BACK)
    b.box(Vector3(0,4.762,-15.10),Vector3(6.94,.052,.075),"records_ceiling_paint")
    for x in [-3.46,3.46]:
        b.box(Vector3(x,4.12,-15.105),Vector3(.041,1.31,.063),"records_ceiling_paint")
    b.box(Vector3(0,2.065,-15.011),Vector3(1.84,2.43,.22),"walnut")
    Walls.paper(b,Vector3(0,2.065,-14.896),1.795,2.40,Vector3.BACK)
    b.box(Vector3(0,.88,-14.76),Vector3(6.79,.26,.22),"walnut")
    for side in [-1.,1.]:
        var x=side*2.09
        b.box(Vector3(x,1.93,-14.89),Vector3(2.40,2.10,.40),"walnut")
        b.box(Vector3(x,2.85,-14.97),Vector3(2.35,.65,.12),"records_blue")
        for post in [-1.,1.]:
            b.box(Vector3(x+post*1.16,2.10,-14.76),Vector3(.083,2.51,.29),"walnut")
            b.box(Vector3(x+post*1.16,2.10,-14.602),Vector3(.022,2.44,.025),"brass")
        for row in 4:
            for col in 4:
                var at=Vector3(x+(col-1.5)*.553,1.19+row*.368,-14.665)
                b.box(at,Vector3(.540,.355,.085),"walnut")
                Print.face(b,"drawer",at+Vector3.BACK*.045,Vector3.RIGHT*.529,Vector3.UP*.345,row+col+int(side>0.)*3)
        for yy in [2.54,3.17]:
            b.box(Vector3(x,yy,-14.80),Vector3(2.35,.068,.38),"walnut")
            b.box(Vector3(x,yy+.014,-14.601),Vector3(2.35,.018,.023),"brass")
        b.box(Vector3(x,3.135,-14.66),Vector3(2.16,.025,.074),"lamp")
        # Bound series and document boxes occupy individual compartments at the top.
        for j in 11:
            var height=[.39,.43,.355,.41][(j+int(side>0.))%4]
            var xx=x+(j-5)*.191
            var stock=["records_red","walnut","records_blue","walnut"][(j+int(side>0.)*2)%4]
            b.box(Vector3(xx,2.58+height*.5,-14.805),Vector3(.169,height,.224),stock)
            b.box(Vector3(xx,2.65,-14.686),Vector3(.151,.027,.016),"brass")
            b.box(Vector3(xx,2.81,-14.687),Vector3(.092,.062,.015),"ivory")
    # A continuous head at the back with a deep rail and a returning shadow line.
    b.box(Vector3(0,3.26,-14.81),Vector3(6.82,.16,.50),"walnut")
    b.box(Vector3(0,3.33,-14.55),Vector3(6.82,.034,.042),"brass")
    b.box(Vector3(0,3.42,-14.85),Vector3(6.94,.15,.57),"records_ceiling_paint")
    # Figure and skyline on genuine enamel. The pneumatic fittings sit below it.
    b.box(Vector3(0,2.60,-14.90),Vector3(1.66,1.14,.11),"brass")
    Print.face(b,"map",Vector3(0,2.60,-14.837),Vector3.RIGHT*1.58,Vector3.UP*1.058)
    for x in [-.77,.77]:
        b.beam(Vector3(x,.90,-14.65),Vector3(x,2.03,-14.65),.063,"metal",16)
        for yy in [1.02,1.47,1.94]:
            b.beam(Vector3(x,yy-.037,-14.65),Vector3(x,yy+.037,-14.65),.081,"brass",16)
    J.rounded(b,Vector3(0,1.52,-14.80),1.33,.83,.37,.082,"records_blue")
    b.box(Vector3(0,1.62,-14.604),Vector3(.72,.095,.028),"brass")
    b.box(Vector3(0,1.626,-14.585),Vector3(.58,.048,.018),"walnut")
    h.plaque(w,root,b,"DOCKET RETURN",Vector3(0,1.32,-14.602),.83,.155,.082)

func view(active,eye,focus):
    var rear=AABB(Vector3(-3.97,.73,-15.34),Vector3(7.94,4.41,.88))
    var behind_cases=eye.z<rear.get_center().z and focus.z>rear.get_center().z
    rear_cases.visible=not active or (not behind_cases and rear.grow(.24).intersects_segment(eye,focus)==null)
    for piece in foreground_fittings:
        piece[0].visible=not active or piece[1].grow(.21).intersects_segment(eye,focus)==null
    for item in lids:
        var r:AABB=item[1]
        # The open back of a coffer only reads from below. At squad height the
        # outside of its slab can cover a whole landing beside the camera ray.
        var looking_down=eye.y>r.get_center().y and focus.y<r.end.y+.32
        item[0].visible=not active or (not looking_down and r.grow(.16).intersects_segment(eye,focus)==null)
    var header=AABB(Vector3(-2.68,3.745,-10.07),Vector3(5.36,.47,.90))
    portal.visible=not active or header.grow(.32).intersects_segment(eye,focus)==null
