extends RefCounted

const P=preload("res://records/records_plan.gd")
const Build=preload("res://court_builder.gd")

static func cornice(b,a,z,span,h):
    b.box(Vector3(a,h,z),Vector3(span,.12,.19),"records_sand")
    b.box(Vector3(a,h-.078,z+.04),Vector3(span,.04,.16),"brass")
    b.box(Vector3(a,h+.092,z-.022),Vector3(span,.065,.105),"records_sand")

static func light(w,b,p):
    var bottom=p+Vector3.DOWN*.33
    b.box(p-Vector3.BACK*.083,Vector3(.235,.80,.095),"walnut")
    for end in [-1.,1.]:
        w.cylinder(b,p+Vector3.UP*end*.335,Vector3(.23,.095,.235),"brass")
    var opal=CylinderMesh.new()
    opal.radial_segments=16
    opal.rings=0
    opal.top_radius=.086
    opal.bottom_radius=.086
    opal.height=.59
    w.solid(b,opal,p,Vector3.ONE,"lamp")
    for angle in [0.,1.25,2.95,4.45]:
        var offset=Vector3(cos(angle),0,sin(angle))*.095
        b.beam(bottom+offset,p+Vector3.UP*.33+offset,.009,"brass",6)

static func badge(b,centre,r):
    var u=Vector3.RIGHT*r
    var v=Vector3.UP*r
    for i in 22:
        var a=TAU*i/22.
        var e=TAU*(i+1)/22.
        var x=u*cos(a)+v*sin(a)*.42
        var y=u*cos(e)+v*sin(e)*.42
        b.beam(centre+x.rotated(Vector3.BACK,.38),centre+y.rotated(Vector3.BACK,.38),.018,"brass",6)
    var bead=SphereMesh.new()
    bead.radial_segments=14
    bead.rings=5
    b.tool("brass").append_from(bead,0,Transform3D(Basis.IDENTITY.scaled(Vector3(.31,.31,.18)),centre))

static func install(w,h,root):
    var rear=h.group(root,"Stair return wall")
    var west=h.group(root,"Clerestory reveal")
    var b=Build.new(rear,h.materials)
    var back=-19.77
    b.box(Vector3(-6.11,6.56,back-.10),Vector3(4.55,11.62,.22),"records_sand")
    for px in [-7.68,-4.12]:
        b.box(Vector3(px,6.52,back+.075),Vector3(.26,11.55,.30),"records_sand")
        for level in [4,6]:
            var y=P.floor_y(level)
            b.box(Vector3(px,y-.29,back+.30),Vector3(.43,.43,.86),"records_sand")
            b.box(Vector3(px,y-.09,back+.30),Vector3(.46,.055,.89),"brass")
    for y in [3.51,7.85,11.89]: cornice(b,-6.09,back+.08,4.43,y)
    b.box(Vector3(-5.89,6.07,back+.059),Vector3(1.64,1.17,.072),"brass")
    b.box(Vector3(-5.89,6.07,back+.107),Vector3(1.57,1.10,.035),"records_blue")
    badge(b,Vector3(-5.89,6.21,back+.14),.51)
    w.letter(rear,"CIVIC   INDEX",Vector3(-5.89,5.78,back+.14),.105,"#f6e0ae").visibility_range_end=25.
    for px in [-7.05,-4.75]: light(w,b,Vector3(px,5.75,back+.22))
    b.finish(["records_sand"])
    b=Build.new(west,h.materials)
    var x=-8.24
    var win=P.DATA.data.westWindow
    var centre=(win[0]+win[1])*.5
    b.box(Vector3(x,6.58,-15.01),Vector3(.14,11.66,5.42),"records_sand")
    b.box(Vector3(x,(win[2]+.75)*.5,centre),Vector3(.14,win[2]-.75,win[1]-win[0]),"records_sand")
    b.box(Vector3(x,(12.41+win[3])*.5,centre),Vector3(.14,12.41-win[3],win[1]-win[0]),"records_sand")
    for z in [win[0],win[1]]:
        b.box(Vector3(x+.075,5.85,z),Vector3(.16,8.40,.13),"records_sand")
        b.box(Vector3(x+.115,5.85,z),Vector3(.072,8.34,.045),"brass")
    for y in [win[2],5.09,win[3]]:
        b.box(Vector3(x+.07,y,centre),Vector3(.24,.107,win[1]-win[0]+.16),"brass")
    # The slender jambs carry each turn into the west wall and leave a 1.60 m flight clear.
    for z in [-19.15,-12.60]:
        b.box(Vector3(-7.77,5.51,z),Vector3(.26,9.53,.29),"records_sand")
        for y in [.91,2.75,4.93,7.09,9.26]:
            b.box(Vector3(-7.77,y,z),Vector3(.35,.105,.37),"brass")
    b.finish(["records_sand"])
    return [rear,west]

static func reading_cornice(w,h,b):
    cornice(b,0,-14.62,7.87,3.99)
    var y=.75
    # The return is a brass and glass vertical, set into the walnut niche between the drawers.
    b.box(Vector3(0,2.12,-14.61),Vector3(1.98,2.73,.20),"walnut")
    for x in [-.92,.92]: b.box(Vector3(x,2.12,-14.49),Vector3(.058,2.70,.064),"brass")
    for x in [-.62,.5]:
        b.beam(Vector3(x,y+.21,-14.39),Vector3(x,3.61,-14.39),.050,"brass",12)
        for yy in [1.02,1.91,3.30]: b.beam(Vector3(x,yy-.042,-14.39),Vector3(x,yy+.042,-14.39),.068,"metal",12)
    b.box(Vector3(0,1.58,-14.38),Vector3(.64,.73,.28),"records_blue")
    b.box(Vector3(0,1.65,-14.22),Vector3(.41,.085,.05),"brass")
    light(w,b,Vector3(0,2.73,-14.37))

static func soffit(w,h,storey,y,rect):
    var b=Build.new(storey,h.materials)
    var z=rect.end.y
    b.box(Vector3(rect.get_center().x,y-.21,z-.09),Vector3(rect.size.x,.18,.25),"records_sand")
    b.box(Vector3(rect.get_center().x,y-.31,z-.06),Vector3(rect.size.x-.02,.042,.17),"brass")
    for x in [-2.48,1.22]:
        w.cylinder(b,Vector3(x,y-.24,z-.67),Vector3(.58,.14,.58),"brass")
        var shade=SphereMesh.new()
        shade.radial_segments=16
        shade.rings=5
        w.solid(b,shade,Vector3(x,y-.315,z-.67),Vector3(.45,.17,.45),"lamp")
    b.finish()
