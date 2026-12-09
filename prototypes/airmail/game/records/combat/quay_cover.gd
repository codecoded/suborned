extends RefCounted

# The counter, mast and two parked cars already exist in the street. Sample the
# navigable sides of their solids; a reserved spot is only useful from an angle
# where the prop really interrupts the low sightline.
const LOW = .70
const EYE = 1.33
var g
var solids = []
var places = []
var moving_car = []
var states = {}

func setup(city):
    g = city
    var hall = g.L.HARBOUR.data.ticketHall
    var origin = g.L.rect(hall.rect).position
    for kind in ["desk","clockMast"]:
        var f = hall.fixtures[kind]
        add_solid(kind,AABB(Vector3(origin.x+f[0],0,origin.y+f[1]),Vector3(f[2],f[4],f[3])),"stone")
    var car = g.world.car
    var bounds = car.global_transform * car.get_aabb()
    car_body("getaway",bounds)
    var shape = g.world.traffic.stock.Sedan
    var box = Transform2D(PI*.5,Vector2.ZERO) * shape
    for part in car_body("saloon",AABB(Vector3(box.position.x,0,box.position.y),Vector3(box.size.x,1.6,box.size.y))):
        moving_car.append([part,part.box])

func car_body(id,box):
    # A low bonnet and boot flank a taller passenger compartment. The glass
    # outline cannot make an invisible full-height rectangle over either end.
    var p = box.position
    var s = box.size
    var body = add_solid(id,AABB(Vector3(p.x+.13,0,p.z+.12),Vector3(s.x-.26,.94,s.z-.24)),"metal")
    var cabin = add_solid(id,AABB(Vector3(p.x+s.x*.29,.94,p.z+.26),Vector3(s.x*.46,.54,s.z-.52)),"metal",false)
    return [body,cabin]

func add_solid(id, box, surface, usable=true):
    var solid = {"id":id,"box":box,"surface":surface,"usable":usable,"on":true}
    solids.append(solid)
    return solid

func move_saloon(at, visible, parked):
    for pair in moving_car:
        var bbox:AABB = pair[1]
        bbox.position += Vector3(at.x,0,at.y)
        pair[0].box = bbox
        pair[0].on = visible
    if not moving_car.is_empty(): moving_car[0][0].usable = visible and parked

func contact(a:Vector3,b:Vector3):
    var nearest = null
    var end = b
    for solid in solids:
        if not solid.on: continue
        var box:AABB = solid.box
        var point = box.intersects_segment(a,end)
        if point == null or a.distance_squared_to(point) < .001: continue
        end = point
        nearest = {"point":point,"normal":g.fire.targets.face_normal(box,point),"surface":solid.surface,"id":solid.id}
    return nearest

func corners(solid):
    var box:AABB = solid.box
    var center = Vector2(box.get_center().x,box.get_center().z)
    var half = Vector2(box.size.x,box.size.z)*.5
    var result = []
    for axis in [Vector2.RIGHT,Vector2.DOWN]:
        var along = axis.orthogonal()
        var edge = absf(half.dot(along))
        for signum in [-1.,1.]:
            var side = axis * signum
            var middle = center+side*(absf(half.dot(axis))+.53)
            for offset in [-.85,0.,.85]:
                var foot = middle+along*edge*offset
                if g.nav.clear(foot) and g.world.traffic.space.pedestrian_step(foot,foot):
                    result.append([foot,along,edge*(1.-absf(offset))+.62])
    return result

func rebuild():
    places.clear()
    for solid in solids:
        if not solid.on or not solid.usable: continue
        for spot in corners(solid):
            places.append({"id":solid.id,"foot":spot[0],"along":spot[1],"edge":spot[2]})

func reserved(id,at):
    for other in states:
        if other==id or not g.fire.alive(other): continue
        var state = states[other]
        if state.has("foot") and state.foot.distance_squared_to(at)<1.55: return true
    return false

func choose(id, who, previous=""):
    var origin:Vector2 = g.location(id)
    var viewer:Vector3 = g.people.nodes[who].position+Vector3.UP*EYE
    var best = {}
    var cost = INF
    for p in places:
        var foot:Vector2 = p.foot
        var dist = origin.distance_to(foot)
        if dist>14. or reserved(id,foot): continue
        var feet:Vector3 = g.people.place(foot)
        var obstruction = contact(viewer,feet+Vector3.UP*LOW)
        if obstruction==null or obstruction.id!=p.id: continue
        var near = 0.
        for other in states:
            if other!=id and states[other].get("prop","")==p.id and g.fire.alive(other): near += 3.
        var price = dist + near + (3. if dist<1.35 else 0.) + (6. if p.id==previous else 0.)
        if price>=cost: continue
        # Standing behind the counter can be enough. At a tall end a short,
        # walkable sidestep must actually open a view around its corner.
        for offset in [0.,p.edge,-p.edge]:
            if absf(offset)>2.2: continue
            var peek:Vector2 = foot+p.along*offset
            if not g.nav.clear(peek) or reserved(id,peek) or not g.nav.levels.walk.fixtures.open_span(foot,peek): continue
            var top:Vector3 = g.people.place(peek)+Vector3.UP*EYE
            if not g.fire.targets.clear_line(top,viewer) or contact(top,viewer)!=null: continue
            if price+absf(offset)*.5>=cost: continue
            best={"foot":foot,"peek":peek,"prop":p.id}
            cost=price+absf(offset)*.5
    return best
