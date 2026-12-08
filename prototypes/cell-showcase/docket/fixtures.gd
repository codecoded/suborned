extends RefCounted

const CAR=preload("res://review_car.glb")
const PAVERS=preload("res://review_pavers.jpg")
const WALNUT=preload("res://records/cafe_walnut.jpg")
const LIMESTONE=preload("res://docket/limestone.jpg")
const FONT=preload("res://records/ui/jost-semibold.ttf")
const PEN_HOME=Vector3(-3.009,.998,-.006)
const PEN_GRIP=.058
const PHONE_REST=Vector3(2.285,1.060,.346)
const EAR_PAD=Vector3(.098,-.050,0)
const INK_POINTS=[Vector2(-.065,-.029),Vector2(-.056,-.016),Vector2(-.048,-.037),
    Vector2(-.066,-.047),Vector2(-.044,-.023),Vector2(-.030,-.026),Vector2(-.034,-.037),
    Vector2(-.022,-.028),Vector2(-.011,-.039),Vector2(.003,-.029),Vector2(.038,-.038)]
var finishes={}
var static_meshes={}
var built: Node3D
var paper: Node3D
var pen: Node3D
var receiver: Node3D
var cable: MultiMesh
var call_lamp: MeshInstance3D
var strokes=[]
var route_style: StandardMaterial3D

func pigment(id:String, value:String, metal:=0., rough:=.68, texture:Texture2D=null, scale3:=Vector3.ONE):
    var m=StandardMaterial3D.new()
    m.albedo_color=Color(value)
    m.metallic=metal
    m.roughness=rough
    if texture:
        m.albedo_texture=texture
        m.uv1_triplanar=true
        m.uv1_world_triplanar=true
        m.uv1_scale=scale3
        m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    finishes[id]=m
    return m

func node(parent:Node3D, title:String, at:=Vector3.ZERO):
    var n=Node3D.new()
    n.name=title
    parent.add_child(n)
    n.position=at
    return n

func piece(parent:Node3D, mesh:Mesh, id:String, at:Vector3, turn:=Vector3.ZERO):
    var frame=Transform3D(Basis.from_euler(turn),at)
    # The scenery is stationary. Build one surface per finish for this small set.
    if parent==built:
        if not static_meshes.has(id):
            var batch=SurfaceTool.new()
            batch.begin(Mesh.PRIMITIVE_TRIANGLES)
            static_meshes[id]=batch
        static_meshes[id].append_from(mesh,0,frame)
        return null
    var view=MeshInstance3D.new()
    view.mesh=mesh
    view.material_override=finishes[id]
    parent.add_child(view)
    view.transform=frame
    return view

func box(parent,at:Vector3,size:Vector3,id:String,turn:=Vector3.ZERO):
    var shape=BoxMesh.new()
    shape.size=size
    return piece(parent,shape,id,at,turn)

func disc(parent,at:Vector3,r:float,h:float,id:String,turn:=Vector3.ZERO,top:=-1.):
    var shape=CylinderMesh.new()
    shape.radial_segments=20
    shape.rings=0
    shape.bottom_radius=r
    shape.top_radius=r if top<0. else top
    shape.height=h
    return piece(parent,shape,id,at,turn)

func line(parent,a:Vector3,b:Vector3,r:float,id:String):
    var turn=Basis(Quaternion(Vector3.UP,a.direction_to(b))).get_euler()
    return disc(parent,(a+b)*.5,r,a.distance_to(b),id,turn)

func rounded(at:Vector3,size:Vector3,r:float,id:String):
    r=minf(r,minf(size.x,size.z)*.49)
    var edge=[]
    var h=size*.5
    var centres=[Vector2(h.x-r,h.z-r),Vector2(-h.x+r,h.z-r),Vector2(-h.x+r,-h.z+r),Vector2(h.x-r,-h.z+r)]
    for c in 4:
        for j in 6:
            var a=(c+float(j)/5.)*PI*.5
            edge.append(centres[c]+Vector2(cos(a),sin(a))*r)
    var surface=SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in edge.size():
        var a=Vector3(edge[i].x,h.y,edge[i].y)
        var next=edge[(i+1)%edge.size()]
        var b=Vector3(next.x,h.y,next.y)
        var lo=a-Vector3.UP*size.y
        var lb=b-Vector3.UP*size.y
        for v in [Vector3(0,h.y,0),a,b]:
            surface.set_normal(Vector3.UP)
            surface.add_vertex(v)
        var n=(b-a).cross(Vector3.UP).normalized()*-1.
        for v in [lo,lb,b,lo,b,a]:
            surface.set_normal(n)
            surface.add_vertex(v)
    surface.index()
    piece(built,surface.commit(),id,at)

func lettering(text:String, at:Vector3, pixels:float, color:String):
    var label=Label3D.new()
    label.text=text
    label.font=FONT
    label.font_size=48
    label.pixel_size=pixels/48.
    label.outline_size=0
    label.modulate=Color(color)
    label.double_sided=false
    built.add_child(label)
    label.position=at

func counter(x:float,z:float,width:float,depth:float,overhang:=0.,toe_recess:=0.):
    var radius=minf(.21,depth*.32)
    var pedestal=x+overhang*.5
    var plinth=.19 if toe_recess>0. else .10
    rounded(Vector3(pedestal,plinth*.5,z+toe_recess*.5),Vector3(width-overhang-.075,plinth,depth-.055-toe_recess),radius,"bronze")
    rounded(Vector3(pedestal,(plinth+.868)*.5,z),Vector3(width-overhang-.045,.868-plinth,depth-.04),radius,"stone")
    rounded(Vector3(x,.827,z),Vector3(width,.115,depth),radius,"oxblood")
    rounded(Vector3(x,.897,z),Vector3(width+.02,.027,depth+.014),radius,"gold")
    rounded(Vector3(x,.931,z),Vector3(width+.038,.043,depth+.035),radius,"walnut")

func cabinet():
    # The labelled brass pigeonholes follow the six-by-four grid of Handover Dispatch.
    box(built,Vector3(-3.33,1.35,-1.23),Vector3(2.8,2.7,.38),"walnut")
    var x0=-4.53
    for row in 4:
        for col in 6:
            var x=x0+col*.47
            var y=.99+row*.285
            box(built,Vector3(x,y,-1.024),Vector3(.434,.256,.03),"inset")
            var papers=(col*3+row*5)%5
            if papers:
                box(built,Vector3(x+.012,y-.11+.012*papers,-.953),Vector3(.32,.023*papers,.17),"ivory")
                box(built,Vector3(x-.01,y-.125,-.918),Vector3(.38,.022,.19),"copper")
            box(built,Vector3(x,y-.132,-.922),Vector3(.089,.030,.014),"gold")
    box(built,Vector3(-3.34,2.36,-.98),Vector3(2.75,.30,.21),"oxblood")
    lettering("D I S P A T C H",Vector3(-3.34,2.37,-.865),.193,"#fff0cc")
    for x in [-4.81,-1.85]:
        rounded(Vector3(x,1.44,-1.37),Vector3(.28,2.88,.37),.07,"stone")
        box(built,Vector3(x,2.57,-1.172),Vector3(.035,.45,.015),"gold")

func fit_station(root:Node3D):
    built=node(root,"Harbour Dispatch and motor pool")
    pigment("stone","#c7bbab",.035,.57,LIMESTONE,Vector3.ONE*.55)
    pigment("paving","#c8bfb2",.07,.49,PAVERS,Vector3.ONE*.40)
    pigment("walnut","#ddbb9c",.08,.39,WALNUT,Vector3(.48,.95,.6))
    pigment("bronze","#61504a",.65,.36)
    pigment("gold","#c89b58",.63,.30)
    pigment("copper","#a66a47",.48,.37)
    pigment("oxblood","#792e38",.21,.37)
    pigment("inset","#3a322e")
    pigment("ivory","#f3e2bc",.02,.56)
    pigment("ink","#202d3c")
    pigment("road","#788596",.035,.80,preload("res://assets/road.jpg"),Vector3.ONE*.11)
    pigment("glass","#486478",.37,.25)
    pigment("blue","#185eaa",.06,.38)
    pigment("amber","#bd531f",.12,.32)
    pigment("phone","#75301d",.21,.30)
    pigment("cord","#302b29")
    route_style=pigment("lamp","#ffce76")
    route_style.emission_enabled=true
    route_style.emission=Color("#ffd07a")
    route_style.emission_energy_multiplier=1.2
    box(built,Vector3(0,-.31,-22.),Vector3(175,.30,160),"road")
    box(built,Vector3(0,-.16,-15.3),Vector3(90,.31,37.),"paving")
    box(built,Vector3(0,-.075,3.21),Vector3(90,.16,.17),"stone")
    for k in range(-8,9):
        box(built,Vector3(k*4.2,-.153,6.7),Vector3(1.35,.008,.085),"ivory")
    cabinet()
    counter(-3.36,.167,1.99,.398,0.,.14)
    disc(built,Vector3(PEN_HOME.x,.965,PEN_HOME.z),.043,.025,"bronze",Vector3.ZERO,.037)
    disc(built,Vector3(PEN_HOME.x,.987,PEN_HOME.z),.025,.030,"walnut",Vector3.ZERO,.013)
    counter(2.82,.478,1.32,.47,.55)
    # A wall and a service garage frame the two ends. The clerk and driver's hands
    # both work against quiet pavement when seen from the squad camera.
    box(built,Vector3(-8.08,2.18,-1.87),Vector3(6.55,4.37,1.03),"stone")
    for x in [-10.3,-8.7,-7.1,-5.5]:
        box(built,Vector3(x,1.66,-1.343),Vector3(1.28,1.70,.07),"bronze")
        box(built,Vector3(x,1.66,-1.296),Vector3(1.18,1.55,.055),"glass")
        box(built,Vector3(x,1.67,-1.258),Vector3(.025,1.58,.018),"gold")
    box(built,Vector3(-5.95,2.76,-1.06),Vector3(8.48,.14,.74),"oxblood")
    box(built,Vector3(-5.95,2.84,-1.06),Vector3(8.5,.03,.75),"gold")
    box(built,Vector3(5.08,1.61,-4.15),Vector3(6.81,3.22,.51),"stone")
    box(built,Vector3(4.64,1.26,-3.87),Vector3(4.53,2.52,.12),"inset")
    for k in 11: box(built,Vector3(4.64,1.99+k*.055,-3.78),Vector3(4.43,.037,.095),"bronze")
    box(built,Vector3(4.64,2.86,-3.84),Vector3(4.8,.38,.16),"oxblood")
    lettering("M O T O R   P O O L",Vector3(4.64,2.87,-3.746),.205,"#ffdfa1")
    var car=CAR.instantiate()
    built.add_child(car)
    car.position=Vector3(4.82,.015,-2.18)
    car.rotation.y=-1.13
    var pearl=finishes.ivory.duplicate()
    pearl.albedo_color=Color("#b6c2c0")
    pearl.metallic=.38
    pearl.roughness=.31
    for part in car.find_children("*","MeshInstance3D",true,false):
        for i in part.mesh.get_surface_count():
            var original=part.mesh.surface_get_material(i)
            if original and original.resource_name=="Factory vermilion": part.set_surface_override_material(i,pearl)
    preload("res://docket/harbour.gd").backdrop(self)
    phone_base()
    for id in static_meshes:
        var mesh=static_meshes[id].commit()
        var obj=MeshInstance3D.new()
        obj.name="Set "+id
        obj.mesh=mesh
        obj.material_override=finishes[id]
        built.add_child(obj)
    static_meshes.clear()
    props(root)

func phone_base():
    var p=PHONE_REST
    disc(built,p+Vector3(0,-.083,0),.15,.046,"phone",Vector3.ZERO,.137)
    disc(built,p+Vector3(0,-.049,.034),.083,.027,"gold")
    disc(built,p+Vector3(0,-.033,.034),.058,.009,"ink")
    for i in 9:
        var a=float(i)/11.*TAU
        disc(built,p+Vector3(cos(a)*.055,-.028,.034+sin(a)*.055),.009,.005,"ivory")
    for sign_x in [-1,1]: box(built,p+Vector3(sign_x*.07,-.017,-.038),Vector3(.033,.088,.038),"copper")

func props(root:Node3D):
    paper=node(root,"One blue dispatch docket")
    box(paper,Vector3.ZERO,Vector3(.332,.012,.235),"blue")
    box(paper,Vector3(.012,.007,-.018),Vector3(.246,.006,.129),"ivory")
    box(paper,Vector3(.012,.012,.025),Vector3(.220,.004,.023),"blue")
    box(paper,Vector3(-.088,.012,-.018),Vector3(.023,.004,.068),"copper")
    for z in [-.012,.010,.031]: box(paper,Vector3(.018,.012,z),Vector3(.165,.003,.004),"ink")
    for i in INK_POINTS.size()-1:
        var a=INK_POINTS[i]
        var b=INK_POINTS[i+1]
        strokes.append(line(paper,Vector3(a.x,.014,a.y),Vector3(b.x,.014,b.y),.0024,"ink"))
    pen=node(root,"Desk pen")
    line(pen,Vector3.ZERO,Vector3(0,.108,0),.007,"ink")
    disc(pen,Vector3(0,.012,0),.002,.024,"gold",Vector3.ZERO,.0075)
    disc(pen,Vector3(0,.109,0),.007,.009,"gold")
    receiver=node(root,"Motor pool handset")
    line(receiver,Vector3(-.067,.02,0),Vector3(.067,.02,0),.024,"phone")
    for s in [-1.,1.]:
        line(receiver,Vector3(s*.061,.02,0),Vector3(s*.095,-.004,0),.025,"phone")
        disc(receiver,Vector3(s*.095,-.024,0),.046,.046,"amber",Vector3(0,0,s*.16),.034)
        disc(receiver,Vector3(s*EAR_PAD.x,EAR_PAD.y,0),.038,.012,"ink",Vector3(0,0,s*.16))
    var light_root=node(root,"Records call lamp",PHONE_REST+Vector3(.226,-.058,-.038))
    disc(light_root,Vector3.ZERO,.037,.034,"bronze")
    call_lamp=disc(light_root,Vector3(0,.018,0),.028,.018,"amber")
    cable=MultiMesh.new()
    cable.transform_format=MultiMesh.TRANSFORM_3D
    var cord_mesh=CylinderMesh.new()
    cord_mesh.top_radius=.007
    cord_mesh.bottom_radius=.007
    cord_mesh.height=1
    cord_mesh.rings=0
    cord_mesh.radial_segments=5
    cord_mesh.material=finishes.cord
    cable.mesh=cord_mesh
    cable.instance_count=18
    var coils=MultiMeshInstance3D.new()
    coils.multimesh=cable
    root.add_child(coils)

func set_cord(live:bool):
    call_lamp.material_override=finishes.lamp if live else finishes.amber
    var start=PHONE_REST+Vector3(-.072,-.073,.099)
    var end=receiver.to_global(Vector3(-.091,.013,.01))
    var prev=start
    for i in cable.instance_count:
        var t=float(i+1)/cable.instance_count
        var wave=sin(t*PI)
        var next=start.lerp(end,t)+Vector3(-.084*wave,-.12*wave,.079*wave)
        var n=end-start
        if n.length_squared()>.01:
            next.y=maxf(.969,next.y-.1*wave)
        var d=next-prev
        var b=Basis(Quaternion(Vector3.UP,d.normalized())).scaled_local(Vector3(1.,maxf(.001,d.length()),1.))
        cable.set_instance_transform(i,Transform3D(b,(prev+next)*.5))
        prev=next
