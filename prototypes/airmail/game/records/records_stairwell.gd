extends RefCounted

const P=preload("res://records/records_plan.gd")
const Build=preload("res://court_builder.gd")

static func cornice(b,a,z,span,h,face=1.):
    b.box(Vector3(a,h,z),Vector3(span,.12,.19),"records_ceiling_paint")
    b.box(Vector3(a,h-.071,z+.04*face),Vector3(span,.022,.16),"records_wall_lower")
    b.box(Vector3(a,h+.092,z-.022*face),Vector3(span,.065,.105),"records_ceiling_paint")

static func light(w,b,p,angle=0.):
    var out=Vector3.BACK.rotated(Vector3.UP,angle)
    var across=Vector3.RIGHT.rotated(Vector3.UP,angle)
    b.box(p-out*.093,Vector3(.215,.82,.082),"walnut",angle)
    for side in [-1.,1.]:
        b.beam(p+across*.091*side-out*.049-Vector3.UP*.33,p+across*.091*side-out*.049+Vector3.UP*.33,.010,"brass",6)
    # Three opaline flutes share a cast crescent cradle with a stepped collar.
    for k in [-1.,0.,1.]:
        var center=p+across*k*.053+out*(.028 if k==0. else 0.)
        b.beam(center-Vector3.UP*.286,center+Vector3.UP*.286,.048,"lamp",12)
    for sign_y in [-1.,1.]:
        var end=p+Vector3.UP*.322*sign_y
        w.cylinder(b,end,Vector3(.221,.075,.165),"brass")
        w.cylinder(b,end+Vector3.UP*.043*sign_y,Vector3(.158,.027,.118),"brass")
    b.beam(p+out*.062-Vector3.UP*.287,p+out*.062+Vector3.UP*.287,.008,"brass",6)

static func saucer(w,b,p,diameter):
    for part in [[.0,1.,.058,"walnut"],[-.052,.93,.063,"brass"],[-.094,.80,.035,"brass"]]:
        w.cylinder(b,p+Vector3.UP*part[0],Vector3(diameter*part[1],part[2],diameter*part[1]),part[3])
    var shade=SphereMesh.new()
    shade.radial_segments=20
    shade.rings=6
    w.solid(b,shade,p-Vector3.UP*.106,Vector3(diameter*.772,.145,diameter*.772),"lamp")

static func camera_section(w,h,node,bounds,outside):
    if not h.interior_root.has_meta("upper_room_sections"):
        h.interior_root.set_meta("upper_room_sections",[])
    h.interior_root.get_meta("upper_room_sections").append([node,bounds,outside])
    w.occluders.append([node,[bounds]])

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
    var z=-19.77
    # The staff passage turns behind the full-height stair buttress. A camera
    # looking north from the stair must cut this wall to stay on its operative.
    camera_section(w,h,rear,AABB(Vector3(-8.39,.745,z-.21),Vector3(4.56,11.64,.54)),Vector3.FORWARD)
    b.box(Vector3(-6.11,6.56,z-.10),Vector3(4.56,11.63,.22),"records_wall_paint")
    # The high lightwell has one continuous painted finish through all four flights.
    for x in [-7.93,-4.10]:
        b.box(Vector3(x,6.56,z+.025),Vector3(.37,11.60,.21),"records_wall_paint")
        for side in [-1.,1.]:
            var p=Vector3(x+.129*side,.778,z+.105)
            b.beam(p,p+Vector3.UP*11.52,.05,"records_wall_paint",12)
        for level in [4,6]:
            var yy=P.floor_y(level)
            b.box(Vector3(x,yy-.29,z+.15),Vector3(.49,.42,.57),"records_ceiling_paint")
            b.box(Vector3(x,yy-.095,z+.16),Vector3(.51,.041,.60),"brass")
    for yy in [2.74,7.08,12.12]: cornice(b,-6.05,z+.09,4.47,yy)
    # A recessed, walnut-lined directory bay has solid jambs, a sill and a lit crown.
    var y=P.floor_y(4)
    var ex=-5.96
    b.box(Vector3(ex,y+1.35,z+.055),Vector3(2.80,2.64,.075),"walnut")
    for xx in [ex-1.38,ex+1.38]:
        b.box(Vector3(xx,y+1.36,z+.12),Vector3(.15,2.7,.14),"walnut")
        b.beam(Vector3(xx,y+.13,z+.203),Vector3(xx,y+2.63,z+.203),.015,"brass",8)
    cornice(b,ex,z+.15,2.91,y+2.72)
    b.box(Vector3(ex,y+.113,z+.11),Vector3(2.84,.162,.27),"records_sand")
    b.box(Vector3(ex,y+1.43,z+.107),Vector3(1.72,1.46,.065),"brass")
    b.box(Vector3(ex,y+1.43,z+.15),Vector3(1.65,1.39,.031),"records_blue")
    badge(b,Vector3(ex,y+1.60,z+.177),.46)
    w.letter(rear,"CIVIC   INDEX",Vector3(ex,y+1.15,z+.17),.139,"#f2dfc0").visibility_range_end=30.
    for xx in [-7.57,-4.26]:
        b.box(Vector3(xx,5.65,z+.075),Vector3(.27,.895,.16),"records_wall_paint")
        light(w,b,Vector3(xx,5.65,z+.221))
    b.box(Vector3(-7.94,y-.082,-19.09),Vector3(.59,.17,.66),"records_sand")
    w.cylinder(b,Vector3(-7.94,y+.205,-19.09),Vector3(.419,.41,.419),"brass")
    w.cylinder(b,Vector3(-7.94,y+.408,-19.09),Vector3(.44,.054,.44),"brass")
    w.heritage.place(rear,"TerracePlanting",Vector3(-7.94,y+.414,-19.09),1.1,Vector3(.68,1.08,.68),false)
    b.finish(["walnut","records_sand"])
    clerestory(w,h,west)
    close_returns(w,h,root)
    return [rear,west]

static func clerestory(w,h,west):
    var b=Build.new(west,h.materials)
    var x=-8.24
    var win=P.DATA.data.westWindow
    var middle=(win[0]+win[1])*.5
    var start=-19.85
    var end=-12.13
    var height=12.44
    for span in [[start,win[0]],[win[1],end]]:
        b.box(Vector3(x,(height+.75)*.5,(span[0]+span[1])*.5),Vector3(.16,height-.75,span[1]-span[0]),"records_wall_paint")
    for stretch in [[.75,win[2]],[win[3],height]]:
        b.box(Vector3(x,(stretch[0]+stretch[1])*.5,middle),Vector3(.16,stretch[1]-stretch[0],win[1]-win[0]),"records_wall_paint")
    b.box(Vector3(x+.055,win[2]-.063,middle),Vector3(.255,.126,win[1]-win[0]+.24),"records_sand")
    for z in [win[0],win[1]]:
        b.box(Vector3(x+.06,5.85,z),Vector3(.25,8.46,.155),"records_ceiling_paint")
        b.box(Vector3(x+.18,5.85,z),Vector3(.066,8.38,.068),"brass")
    var edges=[win[0]+.038,win[1]-.038]
    for i in 2:
        var a=edges[i]
        var end_z=a+.23 if i==0 else a-.23
        var lo=Vector3(x+.105,win[2]+.042,maxf(a,end_z))
        var side=Vector3.FORWARD*absf(a-end_z)
        var up=Vector3.UP*(win[3]-win[2]-.084)
        b.sheet(lo,lo+side,lo+side+up,lo+up,"records_reeds",Rect2(0,0,absf(a-end_z),up.y))
        b.beam(Vector3(x+.11,win[2],end_z),Vector3(x+.11,win[3],end_z),.019,"brass",8)
    for yy in [win[2],5.09,win[3]]:
        b.box(Vector3(x+.071,yy,middle),Vector3(.28,.095,win[1]-win[0]+.19),"brass")
    for z in [-16.64,-12.55]:
        b.box(Vector3(x+.075,6.58,z),Vector3(.225,11.66,.36),"records_wall_paint")
        for yy in [P.floor_y(0)+.15,P.floor_y(5)-.18,P.floor_y(7)-.18]:
            b.box(Vector3(x+.095,yy,z),Vector3(.25,.042,.39),"brass")
    b.finish(["records_sand"])

static func close_returns(w,h,root):
    # The two return walls close the void between the index cases and the
    # tower cladding. The east return ends at the underside of the staff walk.
    var east=h.group(root,"Bookstack stair return")
    var y=P.floor_y(P.STAFF)-.19
    var bound=AABB(Vector3(-4.089,.75,-19.89),Vector3(.23,y-.75,4.64))
    camera_section(w,h,east,bound,Vector3.RIGHT)
    var b=Build.new(east,h.materials)
    b.box(bound.get_center(),bound.size,"records_wall_paint")
    for z in [-19.64,-15.48]:
        b.box(Vector3(-4.034,(y+.75)*.5,z),Vector3(.22,y-.75,.26),"records_wall_paint")
    for yy in [2.77,7.11,y-.21]:
        b.box(Vector3(-4.055,yy,-17.57),Vector3(.16,.163,4.64),"records_ceiling_paint")
        b.box(Vector3(-4.093,yy-.092,-17.57),Vector3(.078,.025,4.63),"brass")
    b.finish()
    var front=h.group(root,"Stair entrance return")
    bound=AABB(Vector3(-8.30,.75,-12.32),Vector3(4.09,11.69,.16))
    camera_section(w,h,front,bound,Vector3.BACK)
    b=Build.new(front,h.materials)
    b.box(bound.get_center(),bound.size,"records_wall_paint")
    for z_height in [.92,4.90,9.24,12.14]: cornice(b,-6.24,-12.36,4.07,z_height,-1.)
    for x in [-8.12,-4.40]:
        b.box(Vector3(x,6.59,-12.32),Vector3(.29,11.68,.17),"records_wall_paint")
    b.finish()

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
    var mid=rect.get_center().x
    b.box(Vector3(mid,y-.19,z-.073),Vector3(rect.size.x,.198,.215),"records_ceiling_paint")
    b.box(Vector3(mid,y-.294,z-.062),Vector3(rect.size.x-.02,.030,.156),"brass")
    b.box(Vector3(mid,y-.213,z-1.07),Vector3(rect.size.x-.10,.072,.10),"walnut")
    for x in [-3.85,-.62,3.52]:
        b.box(Vector3(x,y-.206,z-.56),Vector3(.108,.064,.91),"records_ceiling_paint")
    for x in [-2.48,1.22]:
        saucer(w,b,Vector3(x,y-.19,z-.67),.56)
    b.finish()

static func landing_saucer(w,b,level):
    if level not in [4,6]: return
    var y=P.floor_y(level)
    b.box(Vector3(-5.90,y-.238,-18.71),Vector3(2.42,.096,.98),"records_ceiling_paint")
    saucer(w,b,Vector3(-5.88,y-.286,-18.72),.52)
