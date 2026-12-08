extends RefCounted

const P=preload("res://records/records_plan.gd")
const Build=preload("res://court_builder.gd")

# These are opaque assemblies. The glass entrance, west lightwell and west exit
# are genuine openings for both the camera and the observation simulation.
static func bounds(w):
    var shell=w.harbour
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
    w.occluders.append([shell.get_node("records_west"),west])
    w.occluders.append([shell.get_node("records_east"),[AABB(Vector3(8.31,low,-24.50),Vector3(.19,15.8,17.48))]])
    w.occluders.append([shell.get_node("records_rear"),[AABB(Vector3(-8.5,low,-24.50),Vector3(17.,15.8,.19))]])
    w.occluders.append([shell.get_node("records_roof"),[AABB(Vector3(-8.5,top-.19,-24.5),Vector3(17.,.19,17.48))]])
    w.occluders.append([shell.get_node("records"),[AABB(Vector3(-8.5,low,-7.20),Vector3(4.74,15.8,3.70)),
        AABB(Vector3(3.76,low,-7.20),Vector3(4.74,15.8,3.70)),AABB(Vector3(-5.85,4.55,-4.60),Vector3(11.70,.59,4.40))]])

static func slab_sight(w,node,rect,y):
    w.occluders.append([node,[AABB(Vector3(rect.position.x,y-.18,rect.position.y),Vector3(rect.size.x,.18,rect.size.y))]])

static func lining(w,h,root):
    var east=h.group(root,"East reading room wall")
    var b=Build.new(east,h.materials)
    var x=3.47
    b.box(Vector3(x,3.16,-11.99),Vector3(.16,4.82,5.72),"records_sand")
    b.box(Vector3(x-.10,1.36,-11.99),Vector3(.08,1.23,5.71),"walnut")
    b.box(Vector3(x-.14,1.99,-11.99),Vector3(.09,.065,5.71),"brass")
    for i in 2:
        var z=-13.73+i*1.32
        b.box(Vector3(x-.11,2.84,z),Vector3(.08,1.16,.83),"brass")
        b.sheet(Vector3(x-.162,2.32,z-.36),Vector3(x-.162,2.32,z+.36),Vector3(x-.162,3.35,z+.36),Vector3(x-.162,3.35,z-.36),"print",Rect2(.013+i*.5,.012,.469,.47))
    for z in [-14.36,-11.61]:
        b.box(Vector3(x-.21,3.24,z),Vector3(.21,.76,.23),"brass")
        b.box(Vector3(x-.33,3.24,z),Vector3(.072,.57,.17),"lamp")
    b.finish(["records_sand"])
    var west=h.group(root,"West reading room wall")
    b=Build.new(west,h.materials)
    # The return opens through to the stair at the back of the west aisle.
    b.box(Vector3(-3.48,3.18,-11.10),Vector3(.16,4.86,2.68),"records_sand")
    b.box(Vector3(-3.37,1.35,-11.10),Vector3(.09,1.20,2.68),"walnut")
    b.box(Vector3(-3.32,1.97,-11.10),Vector3(.12,.062,2.68),"brass")
    h.plaque(w,west,b,"INDEX  ↑",Vector3(-3.34,2.51,-11.65),1.50,.37,.16,PI*.5)
    b.finish(["records_sand"])
    return [east,west]
