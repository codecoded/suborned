extends RefCounted

const Build = preload("res://court_builder.gd")
const PRINT = preload("res://assets/yard_print.jpg")
const Stock = preload("res://interiors/interior_stock.gd")

func finishes(w):
    w.surfaced("archive_ink","#4c5067",0)
    w.surfaced("dispatch_umber","#93674e",0)
    w.surfaced("walnut","#684533",9)
    var covers = w.paint("print","#f0e6d3",0.,.84)
    covers.albedo_texture = PRINT
    var lino = ShaderMaterial.new()
    lino.shader = preload("res://records/office_floor.gdshader")
    lino.set_shader_parameter("marbling",preload("res://records/civic_linoleum.png"))
    w.finishes.lino = lino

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
    var finishes = w.finishes.duplicate()
    finishes.stone = Stock.material("plaster")
    finishes.dispatch_umber = Stock.material("walnut")
    finishes.brass = Stock.material("brass")
    var b = Build.new(parent,finishes)
    # Two actual sorting cabinets sit behind the service desk. The incoming
    # pigeonholes hold dockets; the outward shelves hold cases ready for collection.
    b.box(Vector3(-18.37,1.71,-29.45),Vector3(.18,3.42,8.2),"stone")
    b.box(Vector3(-18.22,.58,-29.45),Vector3(.17,1.12,8.19),"dispatch_umber")
    b.box(Vector3(-18.18,1.17,-29.45),Vector3(.22,.09,8.19),"brass")
    w.heritage.shopfit(parent,"Dispatch",Vector3(-18.215,0,-29.45),PI*.5)
    b.box(Vector3(-16.03,2.93,-33.42),Vector3(4.88,.70,.19),"stone")
    clock_face(w,b,Vector3(-16.04,2.94,-33.27))
    b.finish(["walnut","stone"])
