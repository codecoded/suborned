extends RefCounted

const Records = preload("res://records/records_plan.gd")
const PLAN = preload("res://records/harbour_plan.json")
var built = {}
var fixtures = preload("res://records/footprints.gd").new()

func region_at(p):
    for r in PLAN.data.regions:
        var b = r.bounds
        if Rect2(b[0],b[1],b[2]+.01,b[3]+.01).has_point(p): return r
    return {}

func grid(r, level):
    var key = str(r.id, "/", level)
    if built.has(key): return built[key]
    if level>=4:
        built[key]=Records.floor_grid(level)
        return built[key]
    var floor_data = r.floors[level]
    var step = float(floor_data.step)
    var b = r.bounds
    var origin = Vector2i(roundi(b[0]/step),roundi(b[1]/step))
    var g = AStarGrid2D.new()
    g.region = Rect2i(origin,Vector2i(ceili(b[2]/step)+1,floor_data.rows.size()))
    g.cell_size = Vector2.ONE*step
    g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    g.update()
    g.fill_solid_region(g.region,true)
    for z in floor_data.rows.size():
        var spans = floor_data.rows[z]
        for i in range(0,spans.size(),2):
            g.fill_solid_region(Rect2i(origin.x+int(spans[i]),origin.y+z,int(spans[i+1]-spans[i]),1),false)
    var bounds=Rect2(b[0],b[1],b[2],b[3])
    if level==0: preload("res://records/street_services.gd").reserve(g,bounds)
    if level==0: preload("res://records/rocket_entry.gd").reserve(g,bounds)
    preload("res://records/harbour_gardens.gd").reserve(g,bounds,level)
    if level==0: fixtures.reserve(g)
    built[key] = g
    return g

func clear(p, level):
    if level==0 and fixtures.blocked(p): return false
    var r = region_at(p)
    if r.is_empty() or level<0 or level>Records.STAFF: return false
    if level>=4 and (r.id!="civic" or not Records.floor_contains(p,level)): return false
    if level==0 and Records.inside_ground(p) and not Records.ground_walkable(p): return false
    var g = grid(r,level)
    var cell = Vector2i((p/g.cell_size).round())
    return g.is_in_boundsv(cell) and not g.is_point_solid(cell)

func route(a,b,level):
    var region = region_at(b)
    if region.is_empty() or not clear(b,level): return PackedVector2Array()
    var g = grid(region,level)
    var first = Vector2i((a/g.cell_size).round())
    if not g.is_in_boundsv(first): return PackedVector2Array()
    if g.is_point_solid(first):
        var verge=nearest(a,level)
        if verge.distance_to(a)>1.55: return PackedVector2Array()
        first=Vector2i((verge/g.cell_size).round())
    var last = Vector2i((b/g.cell_size).round())
    var path = g.get_point_path(first,last)
    if path.is_empty(): return PackedVector2Array()
    if level != 0:
        path.remove_at(0)
        if path.is_empty() or not path[-1].is_equal_approx(b): path.append(b)
        return path
    # Preserve the grid centre when starting off-centre beside a jamb. Without
    # it, cutting directly to the second point can cut the corner of a fixture.
    var towards=path[1] if path.size()>1 else b
    if path[0].is_equal_approx(a) or (fixtures.open_span(a,towards) and clear(a.lerp(towards,.5),0)):
        path.remove_at(0)
    if path.is_empty() or not path[-1].is_equal_approx(b): path.append(b)
    var result = PackedVector2Array()
    var previous = a
    for p in path:
        if not fixtures.open_span(previous,p):
            var elbow = Vector2(previous.x,p.y)
            if not (clear(elbow,0) and fixtures.open_span(previous,elbow) and fixtures.open_span(elbow,p)):
                elbow = Vector2(p.x,previous.y)
                if not (clear(elbow,0) and fixtures.open_span(previous,elbow) and fixtures.open_span(elbow,p)):
                    return PackedVector2Array()
            result.append(elbow)
        result.append(p)
        previous = p
    return result

func nearest(at,level=0):
    if clear(at,level): return at
    var r = region_at(at)
    if r.is_empty():
        var best = INF
        for area in PLAN.data.regions:
            var b=area.bounds
            var edge=at.clamp(Vector2(b[0],b[1]),Vector2(b[0]+b[2],b[1]+b[3]))
            if at.distance_squared_to(edge)<best:
                best=at.distance_squared_to(edge)
                r=area
    var g=grid(r,level)
    var centre=Vector2i((at/g.cell_size).round()).clamp(g.region.position,g.region.end-Vector2i.ONE)
    var limit=maxi(g.region.size.x,g.region.size.y)
    for radius in limit:
        for t in range(-radius,radius+1):
            for offset in [Vector2i(t,-radius),Vector2i(t,radius),Vector2i(-radius,t),Vector2i(radius,t)]:
                var id=centre+offset
                if g.is_in_boundsv(id) and not g.is_point_solid(id): return Vector2(id)*g.cell_size
    return at
