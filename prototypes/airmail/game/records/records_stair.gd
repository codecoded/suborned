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

static func facing(b,a,e,c,d,normal,stock):
    if (e-a).cross(c-a).dot(normal)>0.:
        b.sheet(a,e,c,d,stock)
    else:
        b.sheet(d,c,e,a,stock)

static func flight(b,i):
    var spec=P.DATA.data
    var start=P.lane_position(i,false)
    var end=P.lane_position(i,true)
    var bottom=P.floor_y(P.LEVELS[i])
    var top=P.floor_y(P.LEVELS[i+1])
    var direction=Vector3(0,0,signf(end.y-start.y))
    var rise=(top-bottom)/float(spec.risers)
    var going=float(spec.going)
    var half=Vector3.RIGHT*float(spec.width)*.5
    var foot=Vector3(start.x,bottom,start.y)
    var crown=Vector3(end.x,top,end.y)
    # One cast stair with a continuous soffit. The two nose bevels catch the
    # clerestory while the level stepping surfaces keep their measured heights.
    for step in int(spec.risers):
        var p=foot+direction*(step*going)+Vector3.UP*(step*rise)
        var upper=p+Vector3.UP*rise
        facing(b,p-half,p+half,upper+half-Vector3.UP*.015,upper-half-Vector3.UP*.015,-direction,"records_sand")
        var lip=upper+direction*.019
        facing(b,upper-half-Vector3.UP*.015,upper+half-Vector3.UP*.015,lip+half,lip-half,Vector3.UP-direction,"records_sand")
        if step==int(spec.risers)-1: break
        var next=upper+direction*going
        facing(b,lip-half,lip+half,next+half,next-half,Vector3.UP,"records_sand")
        var rib=lip+direction*.023+Vector3.UP*.0015
        facing(b,rib-half,rib+half,rib+half+direction*.013,rib-half+direction*.013,Vector3.UP,"records_nosing")
        var low=p-Vector3.UP*.15
        var other=next-Vector3.UP*.15
        for sign_x in [-1.,1.]:
            var side=half*sign_x
            facing(b,low+side,upper+side,next+side,other+side,side,"records_sand")
    facing(b,foot-half-Vector3.UP*.15,foot+half-Vector3.UP*.15,crown+half-Vector3.UP*(rise+.15),crown-half-Vector3.UP*(rise+.15),Vector3.DOWN,"records_ceiling_paint")
    # Side-mounted shoes preserve the 1.60 m clear flight while the handgrip
    # springs and lands at the same elevation as the horizontal landing rail.
    for sign_x in [-1.,1.]:
        var side=(half+Vector3.RIGHT*.046)*sign_x
        rail(b,[foot+side,crown+side],3)
        for i_post in 4:
            var at=foot.lerp(crown,i_post/3.)+side
            var clamp=at+Vector3.UP*.042
            b.beam(clamp,clamp-Vector3.RIGHT*.092*sign_x,.042,"brass",8)

# Make the rolled handgrip as a swept tube: a corner has a single continuous
# specular highlight and shares its cross-section with the incoming straight.
static func tube(b,path,radius,stock):
    var st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sides=10
    var along=0.
    for i in path.size():
        if i>0: along+=path[i].distance_to(path[i-1])
        var tang=path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
        var side=tang.cross(Vector3.UP).normalized()
        var up=side.cross(tang).normalized()
        for k in sides:
            var angle=TAU*k/sides
            var n=side*cos(angle)+up*sin(angle)
            st.set_normal(n)
            st.set_tangent(Plane(tang,1.))
            st.set_uv(Vector2(along,float(k)/sides))
            st.add_vertex(path[i]+radius*n)
        if i==0: continue
        var first=(i-1)*sides
        for k in sides:
            var v=first+k
            var q=first+(k+1)%sides
            for idx in [v,q,v+sides,q,q+sides,v+sides]: st.add_index(idx)
    for end in [0,path.size()-1]:
        var normal=path[1].direction_to(path.front()) if end==0 else path[end-1].direction_to(path.back())
        st.set_normal(normal)
        st.set_tangent(Plane(normal.cross(Vector3.UP).normalized(),1.))
        st.set_uv(Vector2.ZERO)
        st.add_vertex(path[end])
        var centre=path.size()*sides+(0 if end==0 else 1)
        for k in sides:
            var v=end*sides+k
            var q=end*sides+(k+1)%sides
            for idx in ([centre,q,v] if end==0 else [centre,v,q]): st.add_index(idx)
    b.tool(stock).append_from(st.commit(),0,Transform3D.IDENTITY)

static func rail(b,path,spans,first_post=true,last_post=true):
    var left=[]
    var right=[]
    var grip=[]
    var distances=[0.]
    for i in path.size():
        var tang=path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
        var side=tang.cross(Vector3.UP).normalized()*.029
        left.append(path[i]-side)
        right.append(path[i]+side)
        grip.append(path[i]+Vector3.UP*.925)
        if i>0: distances.append(distances.back()+path[i].distance_to(path[i-1]))
    # The skirt floats off the stringer on metal shoes. This narrow stripe
    # carries the gallery around the turn and lets daylight show beneath it.
    for i in path.size()-1:
        var a=left[i]
        var e=left[i+1]
        var f=right[i]
        var g=right[i+1]
        var side=f-a
        var toe=Vector3.UP*.075
        var lip=Vector3.UP*.287
        facing(b,a+toe,e+toe,e+lip,a+lip,-side,"records_blue")
        facing(b,f+toe,g+toe,g+lip,f+lip,side,"records_blue")
        facing(b,a+lip,e+lip,g+lip,f+lip,Vector3.UP,"brass")
        facing(b,f+toe,g+toe,e+toe,a+toe,Vector3.DOWN,"records_blue")
    for k in [0,path.size()-1]:
        var normal=path[1].direction_to(path[0]) if k==0 else path[k-1].direction_to(path[k])
        var low=Vector3.UP*.075
        var hi=Vector3.UP*.287
        facing(b,left[k]+low,right[k]+low,right[k]+hi,left[k]+hi,normal,"brass")
    tube(b,grip,.039,"brass")
    var segment=0
    for i in spans+1:
        if (i==0 and not first_post) or (i==spans and not last_post): continue
        var dist=distances.back()*i/spans
        while segment+1 < distances.size()-1 and dist>distances[segment+1]: segment+=1
        var weight=clampf(inverse_lerp(distances[segment],distances[segment+1],dist),0.,1.)
        var at=path[segment].lerp(path[segment+1],weight)
        b.beam(at+Vector3.DOWN*.035,at+Vector3.UP*.914,.023,"brass",8)
        b.beam(at+Vector3.UP*.017,at+Vector3.UP*.065,.048,"brass",10)

# Round only internal corners. The same development is used for the enamel
# ribbon and rolled rail, which prevents a corner from drifting off its slab.
static func fillet(points,radius):
    var path=[points[0]]
    for i in range(1,points.size()-1):
        var p=points[i]
        var inward=p.direction_to(points[i-1])
        var outward=p.direction_to(points[i+1])
        var extent=minf(radius,minf(p.distance_to(points[i-1]),p.distance_to(points[i+1]))*.45)
        var center=p+(inward+outward)*extent
        var start=p+inward*extent-center
        var end=p+outward*extent-center
        for j in 6:
            path.append(center+start.slerp(end,float(j)/5.))
    path.append(points.back())
    return path

static func guard_rail(b,a,e):
    rail(b,[a,e],maxi(1,ceili(a.distance_to(e)/1.12)))

static func landing_rect(level):
    # The path-grid landings overlap the flight for reliable pointer selection.
    # Stone ends at the last riser so it cannot swallow the preceding tread.
    var rear=level in [4,6]
    var walk=P.HALF_LANDING if rear else P.FRONT_LANDING
    var seam=P.lane_position(0,rear).y
    if rear: return Rect2(walk.position,Vector2(walk.size.x,seam-walk.position.y))
    return Rect2(Vector2(walk.position.x,seam),Vector2(walk.size.x,walk.end.y-seam))

static func landing(b,level):
    var y=P.floor_y(level)
    var rear=level in [4,6]
    var r=landing_rect(level)
    slab(b,r,y,"records_sand",.20,"records_ceiling_paint")
    var west=P.DATA.data.returnLaneX-P.DATA.data.width*.5-.046
    var east=P.DATA.data.upLaneX+P.DATA.data.width*.5+.046
    for side in [-1.,1.]:
        var edge=r.position.x if side<0. else r.end.x
        b.box(Vector3(edge+side*.0575,y-.0975,r.get_center().y),Vector3(.115,.175,r.size.y),"records_sand")
    var front=r.end.y-.025
    var back=r.position.y+.025
    var seam=r.end.y if rear else r.position.y
    var pts=[Vector3(west,y,seam),Vector3(west,y,back),Vector3(east,y,back),Vector3(east,y,seam)] if rear else [Vector3(west,y,seam),Vector3(west,y,front),Vector3(east,y,front)]
    rail(b,fillet(pts,.245),7 if rear else 5,level==0,not rear)
    if level in [4,5,6]:
        # The two inner rails are a single U-return. Its centre is set by the
        # two flight axes rather than by the visual width of the landing.
        var mid=(P.DATA.data.returnLaneX+P.DATA.data.upLaneX)*.5
        var radius=mid-P.DATA.data.returnLaneX-P.DATA.data.width*.5-.046
        var curve=[]
        for side_step in 7:
            var angle=PI*side_step/6.
            curve.append(Vector3(mid-cos(angle)*radius,y,seam+(-1. if rear else 1.)*sin(angle)*radius))
        rail(b,curve,1,false,false)
