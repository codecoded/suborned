extends RefCounted

const ATLAS=preload("res://records/archive_fittings.webp")
const INK=preload("res://records/records_print.gdshader")
const LIGHT=preload("res://records/records_room_light.png")
const REGIONS={"map": Rect2(512,0,512,512), "ledger": Rect2(0,512,512,512), "reader": Rect2(512,512,512,512)}

static func material():
    var m=ShaderMaterial.new()
    m.resource_name="Civic Records printed fittings"
    m.shader=INK
    m.set_shader_parameter("fittings",ATLAS)
    m.set_shader_parameter("archive_light",LIGHT)
    return m

static func face(b, id: String, at: Vector3, right: Vector3, up: Vector3, drawer=-1, crop=Rect2(0,0,1,1)):
    var cell: Rect2
    if id=="drawer":
        var bin=int(posmod(roundi(at.x*8.+at.y*11.),6)) if drawer<0 else int(posmod(drawer,6))
        cell=Rect2((bin%2)*256,floori(bin/2.)*170,256,170)
    else:
        cell=REGIONS[id]
    cell=cell.grow(-4.5)
    var uv=Rect2((cell.position+cell.size*crop.position)/1024.,cell.size*crop.size/1024.)
    var a=right*.5
    var v=up*.5
    b.sheet(at-a-v,at+a-v,at+a+v,at-a+v,"archive_print",uv)
