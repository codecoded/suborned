extends RefCounted

const P = preload("res://records/records_plan.gd")

static func slab(b,rect,y,material,thickness=.18,soffit=""):
    var c=rect.get_center()
    if soffit=="":
        b.box(Vector3(c.x,y-thickness*.5,c.y),Vector3(rect.size.x,thickness,rect.size.y),material)
        return
    var rim=[Vector3(rect.position.x,y,rect.end.y),Vector3(rect.end.x,y,rect.end.y),
        Vector3(rect.end.x,y,rect.position.y),Vector3(rect.position.x,y,rect.position.y)]
    var down=Vector3.DOWN*thickness
    b.sheet(rim[0],rim[1],rim[2],rim[3],material)
    b.sheet(rim[3]+down,rim[2]+down,rim[1]+down,rim[0]+down,soffit)
    for i in 4:
        var next=rim[(i+1)%4]
        b.sheet(rim[i],rim[i]+down,next+down,next,soffit)

static func ribbon(b,start,end,height,thickness,finish):
    var v=end-start
    var piece=BoxMesh.new()
    piece.size=Vector3(thickness,height,v.length())
    var basis=Basis(Vector3.RIGHT,-atan2(v.y,v.z))
    b.tool(finish).append_from(piece,0,Transform3D(basis,(start+end)*.5))

static func flight(b,i):
    var d=P.DATA.data
    var from=P.lane_position(i,false)
    var to=P.lane_position(i,true)
    var bottom=P.floor_y(P.LEVELS[i])
    var top=P.floor_y(P.LEVELS[i+1])
    var sign_z=signf(to.y-from.y)
    var height=(top-bottom)/int(d.risers)
    var step=float(d.going)
    var width=float(d.width)
    for j in int(d.risers):
        var z=from.y+sign_z*j*step
        var y=bottom+(j+1)*height
        b.box(Vector3(from.x,y-height*.5,z+sign_z*.025),Vector3(width,height+.006,.05),"records_sand")
        if j==int(d.risers)-1: break
        b.box(Vector3(from.x,y-.037,z+sign_z*step*.5),Vector3(width,.074,step+.006),"records_sand")
        b.box(Vector3(from.x,y-.021,z+sign_z*.012),Vector3(width+.012,.035,.032),"records_nosing")
    var a=Vector3(from.x,bottom+.08,from.y)
    var e=Vector3(to.x,top+.08,to.y)
    ribbon(b,a-Vector3.UP*.18,e-Vector3.UP*.18,.16,width,"records_sand")
    for side in [-1.,1.]:
        var beyond=Vector3.RIGHT*side*(width*.5+.025)
        var start=a+beyond
        var end=e+beyond
        ribbon(b,start+Vector3.UP*.13,end+Vector3.UP*.13,.35,.075,"records_blue")
        ribbon(b,start+Vector3.UP*.31,end+Vector3.UP*.31,.032,.087,"brass")
        b.beam(start+Vector3.UP*.85,end+Vector3.UP*.85,.039,"brass",10)
        for post in 4:
            var p=start.lerp(end,post/3.)
            b.beam(p+Vector3.UP*.28,p+Vector3.UP*.83,.024,"records_blue",8)

static func guard_rail(b,a,e):
    var length=a.distance_to(e)
    var spans=maxi(1,ceili(length/1.32))
    b.beam(a+Vector3.UP*.96,e+Vector3.UP*.96,.042,"brass",10)
    for j in spans+1:
        var p=a.lerp(e,float(j)/spans)
        b.beam(p,p+Vector3.UP*.93,.032,"records_blue",8)
    var v=e-a
    b.box((a+e)*.5+Vector3.UP*.24,Vector3(length,.43,.085),"records_blue",-atan2(v.z,v.x))
    b.box((a+e)*.5+Vector3.UP*.46,Vector3(length,.035,.091),"brass",-atan2(v.z,v.x))

static func landing(b,level):
    var y=P.floor_y(level)
    var rect=P.HALF_LANDING if level in [4,6] else P.FRONT_LANDING
    slab(b,rect,y,"records_sand")
    guard_rail(b,Vector3(rect.position.x,y,rect.position.y),Vector3(rect.position.x,y,rect.end.y))
    var back=rect.position.y if level in [4,6] else rect.end.y
    guard_rail(b,Vector3(rect.position.x,y,back),Vector3(rect.end.x,y,back))
    if level in [4,6]:
        guard_rail(b,Vector3(rect.end.x,y,rect.position.y),Vector3(rect.end.x,y,rect.end.y))
