extends RefCounted

const Build = preload("res://court_builder.gd")
const WORKROOMS = preload("res://assets/yard_workrooms.jpg")
const PRINT = preload("res://assets/yard_print.jpg")

func finishes(w):
    w.paint("walnut","#a77451",.03,.49)
    var prints = w.paint("workroom","#eae1cd",0.,.87)
    prints.albedo_texture = WORKROOMS
    var covers = w.paint("print","#f0e6d3",0.,.84)
    covers.albedo_texture = PRINT
    var lino = ShaderMaterial.new()
    lino.shader = preload("res://records/office_floor.gdshader")
    lino.set_shader_parameter("flecks",preload("res://records/terrazzo_chips.jpg"))
    lino.set_shader_parameter("grain",preload("res://assets/finish_pavement.png"))
    lino.set_shader_parameter("marbling",preload("res://records/civic_linoleum.jpg"))
    w.finishes.lino = lino
    var terrazzo = lino.duplicate()
    terrazzo.set_shader_parameter("terrazzo",true)
    w.finishes.records_terrazzo = terrazzo

func clock_face(w,b,at):
    w.cylinder(b,at,Vector3(.59,.09,.59),"brass")
    var dial = SphereMesh.new()
    dial.radius = .30
    dial.height = .6
    dial.rings = 6
    dial.radial_segments = 24
    w.solid(b,dial,at,Vector3(1.,1.,.24),"ivory")
    for i in 12:
        var hand = Vector3(sin(i*TAU/12.),cos(i*TAU/12.),0)
        b.beam(at+hand*.23+Vector3.BACK*.066,at+hand*.259+Vector3.BACK*.066,.012,"dark",5)
    for tip in [Vector3(.16,-.08,0),Vector3(-.14,.10,0)]:
        b.beam(at+Vector3.BACK*.086,at+tip+Vector3.BACK*.086,.012,"dark",5)

func dispatch(w,parent):
    var b = Build.new(parent,w.finishes)
    # The sorting bays are recessed in the wall behind the counter. Their
    # printed depth is the original Harbour workroom art, in two framed bays.
    b.box(Vector3(-18.37,1.71,-29.45),Vector3(.18,3.42,8.2),"stone")
    b.box(Vector3(-18.22,.58,-29.45),Vector3(.17,1.12,8.19),"teal")
    b.box(Vector3(-18.18,1.17,-29.45),Vector3(.22,.09,8.19),"brass")
    for z in [-31.53,-27.48]:
        var x = -18.215
        b.sheet(Vector3(x,.98,z+1.77),Vector3(x,.98,z-1.77),Vector3(x,3.05,z-1.77),Vector3(x,3.05,z+1.77),"workroom",Rect2(.511,.511,.476,.476))
        for dz in [-1.82,1.82]:
            b.box(Vector3(x+.039,2.01,z+dz),Vector3(.13,2.24,.089),"walnut")
        for y in [.975,3.08]: b.box(Vector3(x+.039,y,z),Vector3(.14,.10,3.73),"walnut")
        b.box(Vector3(x+.14,3.13,z),Vector3(.18,.09,3.67),"brass")
        b.box(Vector3(x+.17,3.072,z),Vector3(.15,.032,3.26),"lamp")
    for z in [-27.48,-29.45,-31.4]:
        b.box(Vector3(-16.92,.56,z),Vector3(.043,.71,1.68),"walnut")
        b.box(Vector3(-16.89,.85,z),Vector3(.04,.04,1.48),"brass")
    w.cylinder(b,Vector3(-17.08,1.59,-30.92),Vector3(.06,.7,.06),"brass")
    w.rounded(b,Vector3(-17.08,1.96,-30.92),.45,.14,.37,.10,"lamp")
    b.box(Vector3(-16.03,2.93,-33.42),Vector3(4.88,.70,.19),"stone")
    clock_face(w,b,Vector3(-16.04,2.94,-33.27))
    b.finish(["walnut","stone"])

func records(w,parent):
    var b = Build.new(parent,w.finishes)
    b.box(Vector3(0,3.13,-11.76),Vector3(8.12,.48,.23),"stone")
    b.box(Vector3(0,2.88,-11.56),Vector3(8.12,.11,.26),"brass")
    for x in [-3.87,3.87]:
        b.box(Vector3(x,1.42,-10.15),Vector3(.18,2.83,3.13),"teal")
        b.box(Vector3(x,2.89,-10.15),Vector3(.27,.12,3.22),"stone")
        b.box(Vector3(x,1.02,-8.49),Vector3(.23,2.04,.15),"walnut")
    for i in 2:
        var z = -10.75+i*1.5
        b.sheet(Vector3(-3.76,1.25,z+.53),Vector3(-3.76,1.25,z-.53),Vector3(-3.76,2.54,z-.53),Vector3(-3.76,2.54,z+.53),"print",Rect2((i%2)*.5+.012,.015,.472,.466))
    for s in [-1,1]:
        b.box(Vector3(s*2.59,.51,-10.94),Vector3(.15,1.12,.98),"walnut")
        b.box(Vector3(s*1.22,.60,-10.48),Vector3(2.28,.69,.09),"walnut")
    clock_face(w,b,Vector3(0,3.14,-11.55))
    b.finish(["walnut"])
