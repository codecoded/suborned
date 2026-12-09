extends RefCounted

const Print=preload("res://records/records_print.gd")

# Rounded casework is a single formed profile with a rolled lip. Smooth normals
# continue around the bend, while the broad centre of the top stays planar.
static func rounded(b,p,w,h,d,r,finish):
    var radius=minf(r,minf(w,d)*.49)
    var edge=minf(.024,minf(h*.225,radius*.50))
    var mesh=SurfaceTool.new()
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var outline=[]
    for corner in 4:
        var anchor=Vector2(w*.5-radius,d*.5-radius)*[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)][corner]
        for j in 7:
            var angle=PI*.5*(corner+j/6.)
            var normal=Vector2(cos(angle),sin(angle))
            outline.append([anchor,normal])
    var levels=[[-h*.5,edge,-.87],[-h*.5+edge*.40,edge*.20,-.48],[-h*.5+edge,0.,0.],
        [h*.5-edge,0.,0.],[h*.5-edge*.4,edge*.20,.48],[h*.5,edge,.87]]
    var count=outline.size()
    for level in levels:
        for point in outline:
            var xz=point[0]+point[1]*(radius-level[1])
            var vertex=p+Vector3(xz.x,level[0],xz.y)
            var lateral=sqrt(1.-level[2]*level[2])
            mesh.set_normal(Vector3(point[1].x*lateral,level[2],point[1].y*lateral))
            mesh.set_uv(Vector2(vertex.x+vertex.z,vertex.y))
            mesh.add_vertex(vertex)
    for row in levels.size()-1:
        for i in count:
            var a=row*count+i
            var e=row*count+(i+1)%count
            for idx in [a,e+count,a+count,a,e,e+count]:
                mesh.add_index(idx)
    for side in [-1.,1.]:
        var centre=levels.size()*count+(count+1 if side>0 else 0)
        var flat=p+Vector3.UP*h*.5*side
        mesh.set_normal(Vector3.UP*side)
        mesh.set_uv(Vector2(w*.5,-2.-d*.5) if finish=="walnut" else Vector2(flat.x,flat.z))
        mesh.add_vertex(flat)
        for point in outline:
            var xz=point[0]+point[1]*(radius-edge)
            var vertex=flat+Vector3(xz.x,0,xz.y)
            mesh.set_normal(Vector3.UP*side)
            var uv=Vector2(vertex.x,vertex.z)
            if finish=="walnut": uv=Vector2(vertex.x-p.x+w*.5,-2.-(vertex.z-p.z+d*.5))
            mesh.set_uv(uv)
            mesh.add_vertex(vertex)
        for i in count:
            var a=centre+1+i
            var e=centre+1+(i+1)%count
            for idx in ([centre,a,e] if side>0 else [centre,e,a]):
                mesh.add_index(idx)
    mesh.generate_tangents()
    b.tool(finish).append_from(mesh.commit(),0,Transform3D.IDENTITY)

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
    var right=Vector3.RIGHT.rotated(Vector3.UP,heading)
    var north=Vector3.FORWARD.rotated(Vector3.UP,heading)
    b.box(p,Vector3(.366,.031,.262),"records_red",heading)
    b.box(p+Vector3.UP*.021,Vector3(.346,.031,.245),"ivory",heading)
    for side in [-1.,1.]:
        var centre=p+Vector3.UP*.047+right*side*.084
        var across=right*.168+Vector3.DOWN*side*.020
        Print.face(b,"ledger",centre,across,north*.235,0,Rect2(0. if side<0 else .5,0,.5,1))

static func optical_reader(w,b,p):
    rounded(b,p+Vector3.UP*.048,.63,.096,.54,.078,"walnut")
    rounded(b,p+Vector3.UP*.116,.605,.095,.526,.074,"records_blue")
    rounded(b,p+Vector3(0,.293,-.126),.560,.402,.285,.085,"ivory")
    # The tilted screen is recessed in its hood and faces the reading chair.
    var right=Vector3.RIGHT
    var up=Vector3(0,.94,-.34)
    var out=right.cross(up)
    var mount=p+Vector3(0,.31,.048)
    var layers=[[.477,.281,.000,"brass"],[.452,.256,.007,"walnut"],[.403,.217,.013,"records_blue"]]
    for item in layers:
        var c=mount+out*item[2]
        var sx=right*item[0]*.5
        var sy=up*item[1]*.5
        b.sheet(c-sx-sy,c+sx-sy,c+sx+sy,c-sx+sy,item[3])
    Print.face(b,"reader",mount+out*.017,right*.381,up*.201)
    rounded(b,p+Vector3(0,.508,-.108),.556,.05,.319,.071,"records_blue")
    for x in [-.172,.172]:
        var pos=p+Vector3(x,.171,.166)
        w.cylinder(b,pos,Vector3(.163,.022,.163),"metal")
        w.cylinder(b,pos+Vector3.UP*.014,Vector3(.134,.011,.134),"records_blue")
        w.cylinder(b,pos+Vector3.UP*.021,Vector3(.036,.022,.036),"brass")
        for i in 3:
            var spoke=Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*.057
            b.beam(pos+Vector3.UP*.023,pos+spoke+Vector3.UP*.023,.007,"metal",6)
    for i in 4:
        b.box(p+Vector3(.122+i*.037,.17,-.006),Vector3(.025,.019,.052),"ivory")
    b.beam(p+Vector3(-.18,.187,.217),p+Vector3(.18,.187,.217),.006,"walnut",6)

static func reading_chair(b,p):
    rounded(b,p+Vector3.UP*.462,.49,.098,.456,.103,"records_red")
    rounded(b,p+Vector3(0,.71,.177),.474,.316,.11,.055,"records_red")
    for x in [-.207,.207]:
        var front=p+Vector3(x,.03,-.17)
        var back=p+Vector3(x,.028,.199)
        b.beam(front,p+Vector3(x,.425,-.143),.019,"brass",8)
        b.beam(back,p+Vector3(x,.80,.177),.018,"brass",8)
        b.beam(p+Vector3(x,.39,-.16),p+Vector3(x,.39,.174),.019,"walnut",8)
    b.beam(p+Vector3(-.19,.805,.181),p+Vector3(.19,.805,.181),.020,"brass",8)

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

static func glass_counter(w,b,screen,y):
    var p=Vector3(2.11,y,-9.99)
    rounded(b,p+Vector3.UP*.095,2.22,.19,1.01,.36,"records_sand")
    rounded(b,p+Vector3.UP*.58,2.15,.85,.97,.32,"records_blue")
    rounded(b,p+Vector3.UP*.20,2.19,.043,.99,.32,"brass")
    rounded(b,p+Vector3.UP*1.035,2.22,.13,1.03,.34,"walnut")
    rounded(b,p+Vector3.UP*1.094,2.225,.019,1.034,.341,"brass")
    rounded(b,p+Vector3.UP*1.112,2.19,.034,.996,.326,"walnut")
    var arc=0.
    for i in 17:
        var a=i*PI/16.
        var n=(i+1)*PI/16.
        var here=Vector3(cos(a)*.95,0,sin(a)*.315)+p
        screen.beam(here+Vector3.UP*1.55,here+Vector3.UP*2.30,.010,"metal",5)
        if i==16: break
        var next=Vector3(cos(n)*.95,0,sin(n)*.315)+p
        # UV.x measures distance along the curved screen, with no restart at panel seams.
        var span=here.distance_to(next)
        screen.sheet(here+Vector3.UP*2.33,next+Vector3.UP*2.33,next+Vector3.UP*1.53,here+Vector3.UP*1.53,"records_reeds",Rect2(arc,0,span,1.))
        arc+=span
        for h in [1.52,2.33]: screen.beam(here+Vector3.UP*h,next+Vector3.UP*h,.035,"brass")
    for x in [-.95,.95]:
        screen.beam(p+Vector3(x,1.11,0),p+Vector3(x,2.34,0),.040,"brass")
    rounded(screen,p+Vector3.UP*2.37,2.09,.12,.78,.31,"records_blue")
    rounded(screen,p+Vector3.UP*2.437,2.11,.025,.80,.32,"brass")
    # A ribbed visor terminates the partition, leaving a real speaking opening.
    for x in [-.75,-.44,.44,.75]:
        b.beam(p+Vector3(x,1.15,.37),p+Vector3(x,1.46,.37),.020,"brass",8)
    var bell=p+Vector3(-.49,1.157,.321)
    w.cylinder(b,bell,Vector3(.17,.037,.17),"records_blue")
    var dome=SphereMesh.new()
    dome.radial_segments=16
    dome.rings=5
    w.solid(b,dome,bell+Vector3.UP*.043,Vector3(.135,.087,.135),"brass")
    w.cylinder(b,bell+Vector3.UP*.091,Vector3(.038,.021,.038),"metal")
    book(b,p+Vector3(.36,1.15,.17),.06)
