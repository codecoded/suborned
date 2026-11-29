extends RefCounted

const CAFE_ORIGIN = Vector2(-72.3,-16)
const CAFE_DOOR = Vector2(-74.3,-15)
const DISPATCH_DOOR = Vector2(-13.6,-29.5)
const DISPATCH = Rect2(-18.5,-33.6,4.9,8.3)
const RECEPTION = Rect2(-1.32,-6.15,2.64,3.2)
const READING = Rect2(-3.4,-10.35,6.8,5.)
const DOORS = {"cafe_door": CAFE_DOOR, "dispatch_door": DISPATCH_DOOR, "records_door": Vector2(0,-2.75)}
const TITLES = {"cafe_door":"Corner café", "dispatch_door":"Dispatch office","records_door":"Civic Records"}
const INSIDE = {"cafe_door":Vector2(-75.36,-15.05),"dispatch_door":Vector2(-15.38,-29.50),"records_door":Vector2(0,-4.78)}
const OUTSIDE = {"cafe_door":Vector2(-72.75,-15.),"dispatch_door":Vector2(-12.2,-29.5),"records_door":Vector2(0,.48)}

var cafe_outline = PackedVector2Array()
var cafe_shell
var cafe_roof
var cafe_glass
var dispatch_shell
var dispatch_room

func _init():
    # The two original jambs interrupt the straight return of the October café.
    cafe_outline.append(Vector2(-9,6))
    append_arc(Vector2(7.4,4),2.,90.,-90.)
    cafe_outline.append(Vector2(-3.6,2))
    append_arc(Vector2(-3.6,.6),1.4,90.,180.)
    append_arc(Vector2(-7,-2.4),2.,0.,-180.)

func append_arc(at, radius, start, end):
    for i in 15:
        var p = at+Vector2.RIGHT.rotated(deg_to_rad(lerpf(start,end,i/14.)))*radius
        if cafe_outline.is_empty() or not cafe_outline[-1].is_equal_approx(p): cafe_outline.append(p)

static func cafe_local(at):
    var v = CAFE_ORIGIN-at
    return Vector2(v.y,v.x)

func in_cafe(at):
    return at.distance_squared_to(CAFE_ORIGIN)<116. and Geometry2D.is_point_in_polygon(cafe_local(at),cafe_outline)

func at_room(at):
    if in_cafe(at): return "cafe_door"
    if DISPATCH.has_point(at): return "dispatch_door"
    if READING.has_point(at) or RECEPTION.has_point(at): return "records_door"
    return ""

func blocked(at):
    if DISPATCH.grow(.30).has_point(at):
        var margin = DISPATCH.grow(-.34)
        if absf(at.x-DISPATCH_DOOR.x)<.65 and absf(at.y-DISPATCH_DOOR.y)<.84: return false
        if not margin.has_point(at): return true
        return Rect2(-18.5,-33.6,1.65,8.3).has_point(at) or Rect2(-18.5,-33.6,4.9,.77).has_point(at)
    if at.distance_squared_to(CAFE_ORIGIN)>119.: return false
    var local = cafe_local(at)
    if absf(local.x+1.)<.61 and absf(local.y-2.)<.55: return false
    for i in cafe_outline.size():
        if local.distance_squared_to(Geometry2D.get_closest_point_to_segment(local,cafe_outline[i-1],cafe_outline[i])) < .31*.31: return true
    if not Geometry2D.is_point_in_polygon(local,cafe_outline): return false
    # Counter, double booth, three sets of chairs and the rear service aisle.
    if Rect2(.25,3.03,6.6,2.97).has_point(local) or Rect2(-4.86,3.28,3.28,2.37).has_point(local): return true
    for y in [-1.58,.70,3.05]:
        if Rect2(-8.65,y-.72,2.98,1.44).has_point(local): return true
    return false

func setup(w):
    var at = Vector3(CAFE_ORIGIN.x,-.90,CAFE_ORIGIN.y)
    cafe_shell = w.group("Corner café interior")
    w.heritage.place(cafe_shell,"CornerCafe",at,PI*.5)
    cafe_roof = w.heritage.place(cafe_shell,"CornerCafeRoof",at,PI*.5)
    cafe_glass = w.heritage.place(cafe_shell,"CornerCafeGlass",at,PI*.5,Vector3.ONE,false)
    dispatch_shell = w.group("Dispatch office exterior")
    var build = preload("res://court_builder.gd").new(dispatch_shell,w.finishes)
    build.box(Vector3(-16.05,3.85,-29.45),Vector3(5.35,.30,8.77),"stone")
    build.box(Vector3(-16.05,3.62,-29.45),Vector3(5.26,.13,8.66),"teal")
    build.box(Vector3(-16.05,1.78,-33.62),Vector3(4.95,3.55,.16),"stone")
    build.box(Vector3(-18.46,1.78,-29.5),Vector3(.15,3.55,8.20),"stone")
    build.box(Vector3(-16.05,1.78,-25.32),Vector3(4.90,3.55,.15),"stone")
    for z in [-32.,-27.]:
        build.box(Vector3(-13.61,.52,z),Vector3(.17,1.04,2.9),"teal")
        build.box(Vector3(-13.61,2.13,z),Vector3(.10,2.18,2.9),"glass")
        build.box(Vector3(-13.61,2.17,z),Vector3(.16,.085,2.92),"brass")
        for end in [-1.45,0.,1.45]:
            build.box(Vector3(-13.61,2.17,z+end),Vector3(.18,2.35,.08),"metal")
    build.box(Vector3(-13.6,3.33,-29.5),Vector3(.22,.52,8.2),"teal")
    build.finish(["stone","teal"])
    w.letter(dispatch_shell,"D I S P A T C H",Vector3(-13.46,3.33,-29.5),.27,"#ffe4af",PI*.5)
    dispatch_room = w.group("Dispatch sorting counter")
    var room = preload("res://court_builder.gd").new(dispatch_room,w.finishes)
    room.box(Vector3(-16.05,.045,-29.45),Vector3(4.90,.09,8.30),"ivory")
    room.box(Vector3(-17.51,.56,-29.5),Vector3(1.13,1.1,5.64),"teal")
    room.box(Vector3(-17.51,1.16,-29.5),Vector3(1.26,.10,5.83),"brass")
    room.box(Vector3(-16.05,1.28,-33.45),Vector3(4.8,2.56,.23),"dark")
    for x in 6:
        for y in 4:
            var p = Vector3(-17.94+x*.72,.50+y*.48,-33.27)
            room.box(p,Vector3(.63,.39,.18),"teal")
            room.box(p+Vector3(0,0,.115),Vector3(.20,.063,.055),"brass")
    for i in 3:
        room.box(Vector3(-17.30,1.24,-31.1+i*1.32),Vector3(.45,.055,.33),"ivory",.12*i)
    room.box(Vector3(-17.52,1.49,-29.0),Vector3(.48,.57,.39),"dark")
    room.box(Vector3(-17.29,1.58,-29.),Vector3(.04,.21,.32),"lamp")
    room.finish(["teal"])
    w.letter(dispatch_room,"INWARD   /   OUTWARD",Vector3(-16.05,2.53,-33.29),.14,"#fce5b3")

func draw_for(at, camera, actors):
    var open_cafe = in_cafe(at) or at.distance_to(CAFE_DOOR)<2.65
    cafe_roof.visible = not open_cafe
    cafe_glass.visible = not open_cafe
    var cafe_box = AABB(Vector3(-78.32,0,-25.44),Vector3(10.47,4.42,18.47))
    cafe_shell.visible = open_cafe or not blocks_view(cafe_box,camera,actors)
    var open_dispatch = DISPATCH.grow(.35).has_point(at) or at.distance_to(DISPATCH_DOOR)<2.45
    var dispatch_box = AABB(Vector3(-18.53,0,-33.6),Vector3(4.95,4.05,8.3))
    dispatch_shell.visible = not open_dispatch and not blocks_view(dispatch_box,camera,actors)
    dispatch_room.visible = dispatch_shell.visible or open_dispatch

func blocks_view(box, camera, actors):
    for actor in actors:
        if box.intersects_segment(camera,actor): return true
    return false
