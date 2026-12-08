extends RefCounted

# Trim is skin-deep and joined into the stock batches. A face or rail follows
# the actual outline; the rounded tops have one cap, without coplanar boxes.
static func rounded(b,p,w,h,d,r,finish):
    var outline=[]
    var radius=minf(r,minf(w,d)*.49)
    for corner in 4:
        var angle=corner*PI*.5
        var centre=Vector2(w*.5-radius,d*.5-radius)*[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)][corner]
        for j in 5:
            var t=angle+j*PI/8.
            outline.append(centre+Vector2(cos(t),sin(t))*radius)
    var up=Vector3.UP*h*.5
    for i in outline.size():
        var a=p+Vector3(outline[i].x,0,outline[i].y)
        var next=outline[(i+1)%outline.size()]
        var e=p+Vector3(next.x,0,next.y)
        b.sheet(a+up,e+up,e-up,a-up,finish)
        b.sheet(p+up,e+up,a+up,a+up,finish)
        b.sheet(p-up,a-up,e-up,e-up,finish)

static func inlaid_curve(b,side):
    var path=Curve2D.new()
    path.add_point(Vector2(side*.91,-6.82),Vector2.ZERO,Vector2(0,-1.1))
    path.add_point(Vector2(side*.97,-9.28),Vector2(0,.75),Vector2(0,-1.10))
    path.add_point(Vector2(side*2.71,-12.07),Vector2(0,1.12),Vector2(0,-.75))
    path.add_point(Vector2(side*2.73,-14.34),Vector2(0,.72))
    var length=path.get_baked_length()
    var points=[]
    for i in 35: points.append(path.sample_baked(length*i/34.,true))
    for strip in [[-.094,-.071,"brass"],[-.071,.071,"records_blue"],[.071,.094,"brass"]]:
        var pairs=[]
        for i in points.size():
            var normal=points[maxi(0,i-1)].direction_to(points[mini(points.size()-1,i+1)]).orthogonal()
            var a=points[i]+normal*strip[0]
            var e=points[i]+normal*strip[1]
            pairs.append([Vector3(a.x,.758,a.y),Vector3(e.x,.758,e.y)])
        for j in pairs.size()-1:
            var a=pairs[j][0]
            var e=pairs[j][1]
            var c=pairs[j+1][1]
            var d=pairs[j+1][0]
            if (e-a).cross(c-a).y>0: b.sheet(a,e,c,d,strip[2])
            else: b.sheet(d,c,e,a,strip[2])

static func book(b,p,heading=0.):
    b.box(p,Vector3(.36,.045,.255),"records_red",heading)
    for s in [-1.,1.]:
        var start=p+Vector3(s*.008,.056,0).rotated(Vector3.UP,heading)
        var end=p+Vector3(s*.15,.034,0).rotated(Vector3.UP,heading)
        var dz=Vector3.BACK.rotated(Vector3.UP,heading)*.115
        if s>0: b.sheet(start-dz,start+dz,end+dz,end-dz,"ivory")
        else: b.sheet(end-dz,end+dz,start+dz,start-dz,"ivory")

static func optical_reader(w,b,p):
    rounded(b,p+Vector3.UP*.057,.54,.114,.43,.066,"records_blue")
    rounded(b,p+Vector3(0,.22,-.08),.48,.29,.26,.062,"ivory")
    b.box(p+Vector3(0,.28,.06),Vector3(.389,.202,.028),"brass")
    b.box(p+Vector3(0,.28,.08),Vector3(.34,.160,.014),"records_blue")
    b.box(p+Vector3(0,.28,.09),Vector3(.289,.126,.01),"lamp")
    for x in [-.166,.166]:
        var pos=p+Vector3(x,.135,.159)
        w.cylinder(b,pos,Vector3(.122,.024,.122),"metal")
        w.cylinder(b,pos+Vector3.UP*.015,Vector3(.032,.02,.032),"brass")
        for i in 3:
            var tip=pos+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*.043
            b.beam(pos+Vector3.UP*.014,tip+Vector3.UP*.014,.007,"records_blue",5)

static func settle(b,p):
    for z in [-.76,.76]:
        for x in [-.22,.22]:
            b.beam(p+Vector3(x,0,z),p+Vector3(x,.39,z),.031,"brass")
        b.beam(p+Vector3(.31,.40,z),p+Vector3(.31,.68,z),.029,"brass")
        b.beam(p+Vector3(.31,.68,z),p+Vector3(-.23,.68,z),.028,"brass")
    rounded(b,p+Vector3(0,.417,0),.64,.17,1.83,.078,"records_red")
    rounded(b,p+Vector3(-.236,.68,0),.144,.45,1.82,.068,"records_red")
    for i in 8:
        var z=-.744+i*.211
        b.beam(p+Vector3(-.155,.51,z),p+Vector3(-.155,.866,z),.006,"walnut",5)

static func glass_counter(b,y):
    var p=Vector3(2.11,y,-9.99)
    rounded(b,p+Vector3.UP*.095,2.22,.19,1.01,.36,"records_sand")
    rounded(b,p+Vector3.UP*.58,2.15,.85,.97,.32,"records_blue")
    rounded(b,p+Vector3.UP*.20,2.19,.043,.99,.32,"brass")
    rounded(b,p+Vector3.UP*1.035,2.22,.13,1.03,.34,"walnut")
    rounded(b,p+Vector3.UP*1.113,2.22,.027,1.03,.34,"brass")
    var arc=0.
    for i in 17:
        var a=i*PI/16.
        var n=(i+1)*PI/16.
        var here=Vector3(cos(a)*.95,0,sin(a)*.315)+p
        b.beam(here+Vector3.UP*1.55,here+Vector3.UP*2.30,.010,"metal",5)
        if i==16: break
        var next=Vector3(cos(n)*.95,0,sin(n)*.315)+p
        # UV.x measures distance along the curved screen, with no restart at panel seams.
        var span=here.distance_to(next)
        b.sheet(here+Vector3.UP*2.33,next+Vector3.UP*2.33,next+Vector3.UP*1.53,here+Vector3.UP*1.53,"records_reeds",Rect2(arc,0,span,1.))
        arc+=span
        for h in [1.52,2.33]: b.beam(here+Vector3.UP*h,next+Vector3.UP*h,.035,"brass")
    for x in [-.95,.95]:
        b.beam(p+Vector3(x,1.11,0),p+Vector3(x,2.34,0),.040,"brass")
    book(b,p+Vector3(.43,1.15,.15),.06)
