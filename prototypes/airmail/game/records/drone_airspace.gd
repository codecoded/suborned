extends RefCounted

# Flight only needs the blocks around the operator. The swept hull also stops
# fast motion at thin decks between frames.
const HULL = .23
var blocks: Array[AABB] = []
var beams = []
var zone: AABB

func prepare(g, home: Vector3, reach: float):
    blocks.clear()
    beams.clear()
    zone = AABB(home, Vector3.ZERO).grow(reach + 2.)
    for box in g.fire.targets.occluders: add_box(box)
    for box in g.world.streets.machines.bounds.values(): add_box(box)
    var plan = g.L.HARBOUR.data
    for tower in plan.towers:
        var base = float(tower.get("base", 0.))
        add_box(AABB(Vector3(tower.x-tower.w*.5,base,tower.z-tower.d*.5), Vector3(tower.w,tower.h-base,tower.d)))
    for pier in g.nav.levels.PRECINCT.data.piers:
        add_box(AABB(Vector3(pier[0]-.52,0.,pier[1]-.52),Vector3(1.04,plan.heights[1],1.04)))
    for lift in plan.lifts:
        var s = lift.shaft
        var top = float(plan.heights[lift.stops[-1]]) + 2.3
        add_box(AABB(Vector3(s.x-s.r,0.,s.z-s.r), Vector3(s.r*2.,top,s.r*2.)))
    for stair in plan.stairs:
        var a = Vector3(stair.a.x,plan.heights[stair.a.level]-.22,stair.a.z)
        var b = Vector3(stair.b.x,plan.heights[stair.b.level]-.22,stair.b.z)
        add_beam(a,b,stair.width*.5,.28)
    for line in plan.rail:
        for i in range(1,line.shape.size()):
            var a = line.shape[i-1]
            var b = line.shape[i]
            add_beam(Vector3(a[0],line.height-.55,a[1]),Vector3(b[0],line.height-.55,b[1]),1.05,.65)

func add_box(box: AABB):
    if zone.intersects(box): blocks.append(box.grow(HULL))

func add_beam(a: Vector3, b: Vector3, half_width: float, half_height: float):
    var length = a.distance_to(b)
    var bounds = AABB(a,Vector3.ZERO).expand(b).grow(half_width+half_height+HULL)
    if length < .01 or not zone.intersects(bounds): return
    var basis = Basis.looking_at((b-a)/length,Vector3.UP)
    var inverse = Transform3D(basis,(a+b)*.5).affine_inverse()
    var half = Vector3(half_width,half_height,length*.5)
    beams.append([inverse,AABB(-half,half*2.).grow(HULL),bounds])

func clear_span(a: Vector3, b: Vector3) -> bool:
    for box in blocks:
        if box.has_point(a) or box.intersects_segment(a,b) != null: return false
    for beam in beams:
        if not beam[2].has_point(a) and beam[2].intersects_segment(a,b)==null: continue
        var start: Vector3 = beam[0]*a
        if beam[1].has_point(start) or beam[1].intersects_segment(start,beam[0]*b) != null: return false
    return true

func open_flight(g, a: Vector3, b: Vector3) -> bool:
    var foot = Vector2(b.x,b.z)
    if b.y < g.L.floor_height(foot)+HULL or not clear_span(a,b): return false
    if minf(a.y,b.y)<2.1 and not g.world.traffic.space.pedestrian_step(Vector2(a.x,a.z),foot,HULL): return false
    return true

func slide(g, start: Vector3, desired: Vector3, home: Vector3, reach: float) -> Vector3:
    var end = home + (desired-home).limit_length(reach)
    if open_flight(g,start,end): return end
    var result = start
    for axis in [1,0,2]:
        var along = result
        along[axis] = end[axis]
        if along != result and along.distance_squared_to(home)<=reach*reach and open_flight(g,result,along): result=along
    return result
