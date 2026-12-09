extends RefCounted

const P=preload("res://records/records_plan.gd")
const Build=preload("res://court_builder.gd")
const EAST_LINING=AABB(Vector3(3.14,.75,-14.87),Vector3(.45,4.84,5.78))
const WEST_LINING=AABB(Vector3(-3.58,.75,-12.48),Vector3(.43,4.89,2.77))
const FRONT_PIERS=[
    AABB(Vector3(-8.50,.75,-7.20),Vector3(4.74,15.8,3.70)),
    AABB(Vector3(3.76,.75,-7.20),Vector3(4.74,15.8,3.70)),
    AABB(Vector3(-5.85,4.55,-4.60),Vector3(11.70,.59,4.40)),
]

# These are opaque assemblies. The glass entrance, west lightwell and west exit
# are genuine openings for both the camera and the observation simulation.
static func west_panels():
    var door=P.DATA.data
    var wind=door.westWindow
    var west=[]
    var jamb=door.staffDoorWidth*.5
    var low=door.streetFloor
    var top=15.8+low
    for span in [[-24.50,door.staffDoorZ-jamb,low,top],
            [door.staffDoorZ-jamb,door.staffDoorZ+jamb,low,door.skywalkFloor],
            [door.staffDoorZ-jamb,door.staffDoorZ+jamb,door.skywalkFloor+door.staffDoorHeight,top],
            [door.staffDoorZ+jamb,wind[0],low,top],[wind[0],wind[1],low,wind[2]],
            [wind[0],wind[1],wind[3],top],[wind[1],-7.02,low,top]]:
        west.append(AABB(Vector3(-8.5,span[2],span[0]),Vector3(.19,span[3]-span[2],span[1]-span[0])))
    return west

const EAST_SHELL=AABB(Vector3(8.31,.75,-24.50),Vector3(.19,15.8,17.48))
const REAR_SHELL=AABB(Vector3(-8.50,.75,-24.50),Vector3(17.,15.8,.19))

static func bounds(w):
    var shell=w.harbour
    var top=P.DATA.data.streetFloor+15.8
    var west=west_panels()
    w.occluders.append([shell.get_node("records_west"),west])
    w.occluders.append([shell.get_node("records_east"),[EAST_SHELL]])
    w.occluders.append([shell.get_node("records_rear"),[REAR_SHELL]])
    w.occluders.append([shell.get_node("records_roof"),[AABB(Vector3(-8.5,top-.19,-24.5),Vector3(17.,.19,17.48))]])
    w.occluders.append([shell.get_node("records"),FRONT_PIERS])

static func inside_shell(w,h,root):
    var groups=[]
    for spec in [["records_west",Vector3.RIGHT,west_panels()],["records_rear",Vector3.BACK,[REAR_SHELL]],["records_east",Vector3.LEFT,[EAST_SHELL]]]:
        var normal:Vector3=spec[1]
        var across=Vector3.UP.cross(normal)
        var node=h.group(root,"Inside "+spec[0])
        var b=Build.new(node,h.materials)
        for panel in spec[2]:
            # The measured gaps include the glazed stair and the staff door.
            var mid=panel.get_center()+normal*(.5*normal.abs().dot(panel.size)+.014)
            var width=across.abs().dot(panel.size)
            var side=across*width*.5
            var up=Vector3.UP*panel.size.y*.5
            b.sheet(mid-side-up,mid+side-up,mid+side+up,mid-side+up,"records_plaster")
            for y in [P.floor_y(P.STUDY)-.14,P.floor_y(P.STAFF)-.14,P.floor_y(P.STAFF)+3.30]:
                if y<panel.position.y+.10 or y>panel.end.y-.10: continue
                var rail=Vector3(mid.x,y,mid.z)+normal*.033
                b.box(rail,across.abs()*width+normal.abs()*.066+Vector3.UP*.085,"records_sand")
        b.finish()
        groups.append([node,w.harbour.get_node(NodePath(spec[0]))])
    return groups

static func slab_sight(w,node,rect,y):
    w.occluders.append([node,[AABB(Vector3(rect.position.x,y-.18,rect.position.y),Vector3(rect.size.x,.18,rect.size.y))]])

static func dado(b,wall_x,side,lo,hi):
    var z=(lo+hi)*.5
    var length=hi-lo
    b.box(Vector3(wall_x,1.35,z),Vector3(.10,1.20,length),"walnut")
    for trim in [[.85,.15,.12],[1.76,.073,.12],[1.93,.085,.15]]:
        b.box(Vector3(wall_x+side*.032,trim[0],z),Vector3(trim[2],trim[1],length),"walnut")
    b.box(Vector3(wall_x+side*.094,1.971,z),Vector3(.033,.025,length-.04),"brass")
    var bays=roundi(length/1.1)
    for i in bays+1:
        var centre=lerpf(lo+.040,hi-.040,float(i)/bays)
        b.box(Vector3(wall_x+side*.065,1.36,centre),Vector3(.047,.86,.074),"walnut")

static func lantern(w,b,wall_x,side,z):
    var p=Vector3(wall_x,3.04,z)
    b.box(p,Vector3(.083,.91,.38),"walnut")
    b.box(p+Vector3.RIGHT*side*.056,Vector3(.045,.82,.301),"brass")
    var centre=p+Vector3.RIGHT*side*.181
    var glass=CylinderMesh.new()
    glass.radial_segments=20
    glass.rings=0
    glass.height=.584
    glass.top_radius=.104
    glass.bottom_radius=.104
    w.solid(b,glass,centre,Vector3.ONE,"lamp")
    for end in [-1.,1.]:
        w.cylinder(b,centre+Vector3.UP*end*.31,Vector3(.256,.077,.256),"brass")
    for turn in [-.68,.68]:
        var fin=centre+Vector3(side*cos(turn),0,sin(turn))*.111
        b.beam(fin-Vector3.UP*.32,fin+Vector3.UP*.32,.010,"brass",6)

static func lining(w,h,root):
    var east=h.group(root,"East reading room wall")
    var b=Build.new(east,h.materials)
    var x=3.47
    b.box(Vector3(x,3.16,-11.99),Vector3(.16,4.82,5.72),"records_sand")
    dado(b,x-.13,-1.,-14.82,-9.18)
    h.plaque(w,east,b,"PUBLIC APPOINTMENTS",Vector3(x-.13,2.88,-12.95),1.55,.33,.12,-PI*.5)
    for z in [-14.36,-11.61]:
        lantern(w,b,x-.13,-1.,z)
    for y in [4.14,4.55]:
        b.box(Vector3(x-.12,y,-12.),Vector3(.19,.078,5.65),"records_plaster")
    b.box(Vector3(x-.19,4.12,-12.),Vector3(.058,.026,5.63),"brass")
    b.finish(["records_sand"])
    var west=h.group(root,"West reading room wall")
    b=Build.new(west,h.materials)
    # The return opens through to the stair at the back of the west aisle.
    b.box(Vector3(-3.48,3.18,-11.10),Vector3(.16,4.86,2.68),"records_sand")
    dado(b,-3.34,1.,-12.44,-9.76)
    h.plaque(w,west,b,"INDEX  ↑",Vector3(-3.34,2.51,-11.65),1.50,.37,.16,PI*.5)
    b.finish(["records_sand"])
    return [east,west]
