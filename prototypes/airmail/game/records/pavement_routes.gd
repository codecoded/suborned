extends RefCounted

# Normal civic foot traffic has its own grid. The street survey supplies the
# physical obstacles; paving and painted crossings supply the right of way.
# Prefer the through pavement, leaving the last few metres for the shop approach.
const LANES = [
    Rect2(-85,-2.2,50,3.5), Rect2(-65,-24.9,3.2,25), Rect2(-61,-10.9,27,3.2),
    Rect2(-69,-23.8,34,3), Rect2(-46,-33,3,32),
    Rect2(-18,-29.8,32,3), Rect2(-14,-29,3.3,30), Rect2(9.2,-27,3,31),
    Rect2(-81,19.2,46,2.8), Rect2(-60.6,20.5,3.4,20), Rect2(-58,34,22,3.2),
    Rect2(29,-22.1,48,3.3), Rect2(30,-9.2,44,3.3), Rect2(53.8,-28,3,24),
]
var grid=AStarGrid2D.new()
var plots: Array[Rect2]=[]
var stripes: Array[Rect2]=[]
var physical
var fixtures

func setup(nav):
    fixtures=nav.levels.walk.fixtures
    physical=nav.nav
    grid.region=physical.region
    grid.cell_size=physical.cell_size
    grid.diagonal_mode=physical.diagonal_mode
    grid.default_compute_heuristic=physical.default_compute_heuristic
    grid.default_estimate_heuristic=physical.default_estimate_heuristic
    grid.update()
    grid.fill_solid_region(grid.region,true)
    var area=Rect2(Vector2(grid.region.position)*grid.cell_size,Vector2(grid.region.size)*grid.cell_size)
    for box in nav.HARBOUR.data.paving.plots:
        var rect=nav.rect(box)
        if area.intersects(rect): plots.append(rect.grow(-.28))
    for c in nav.HARBOUR.data.crossings:
        var size=Vector2(c.span+1.6,c.width-.58)
        if c.axis=="z": size=Vector2(size.y,size.x)
        stripes.append(Rect2(nav.point(c.at)-size*.5,size))
    for rect in plots: paint(rect,physical,nav,false)
    for rect in stripes: paint(rect,physical,nav,true)
    for lane in LANES:
        var cells=cell_bounds(lane)
        grid.fill_weight_scale_region(cells,1.)

func cell_bounds(rect):
    var lo=Vector2i((rect.position/grid.cell_size).ceil())
    var end=Vector2i((rect.end/grid.cell_size).floor())+Vector2i.ONE
    return Rect2i(lo,end-lo).intersection(grid.region)

func paint(rect,physical,nav,crossing):
    var cells=cell_bounds(rect)
    for y in range(cells.position.y,cells.end.y):
        for x in range(cells.position.x,cells.end.x):
            var id=Vector2i(x,y)
            if physical.is_point_solid(id): continue
            var p=Vector2(id)*grid.cell_size
            if nav.rooms.at_room(p)!="": continue
            grid.set_point_solid(id,false)
            var a=p-rect.position
            var b=rect.end-p
            var edge=minf(minf(a.x,a.y),minf(b.x,b.y))
            var weight=1. if edge>=.8 and edge<=3.4 else 1.42
            if crossing: weight=1.05 if edge>.45 else 1.65
            grid.set_point_weight_scale(id,weight)

func on_surface(p):
    for rect in plots:
        if rect.has_point(p): return true
    for stripe in stripes:
        if stripe.has_point(p): return true
    return false

func clear(p):
    var id=Vector2i((p/grid.cell_size).round())
    return grid.is_in_boundsv(id) and not grid.is_point_solid(id) and on_surface(p)

func open_step(a,b):
    if clear(b): return clear_span(grid,fixtures,a,b)
    if clear(a): return false
    var entry=nearest_pavement(a)
    return entry!=null and b.distance_squared_to(entry)<a.distance_squared_to(entry) and clear_span(physical,fixtures,a,b)

func nearest_pavement(a):
    var start=Vector2i((a/grid.cell_size).round())
    var best=null
    var limit=1.55*1.55
    for y in range(-3,4):
        for x in range(-3,4):
            var cell=start+Vector2i(x,y)
            if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell): continue
            var p=Vector2(cell)*grid.cell_size
            var d=a.distance_squared_to(p)
            if d<limit and clear_span(physical,fixtures,a,p):
                limit=d
                best=p
    return best

func route(a,b,obstacles=[]):
    if not clear(b): return PackedVector2Array()
    var start=Vector2i((a/grid.cell_size).round())
    if not grid.is_in_boundsv(start): return PackedVector2Array()
    var entry=a
    if not clear(a):
        entry=nearest_pavement(a)
        if entry==null: return PackedVector2Array()
        start=Vector2i((entry/grid.cell_size).round())
    var goal=Vector2i((b/grid.cell_size).round())
    var changed: Array[Vector2i]=[]
    for other in obstacles:
        var r=other[1]+.34
        var box=cell_bounds(Rect2(other[0]-Vector2.ONE*r,Vector2.ONE*2.*r))
        for y in range(box.position.y,box.end.y):
            for x in range(box.position.x,box.end.x):
                var tile=Vector2i(x,y)
                if tile==goal or tile==start or grid.is_point_solid(tile): continue
                if (Vector2(tile)*grid.cell_size).distance_squared_to(other[0])<r*r:
                    grid.set_point_solid(tile,true)
                    changed.append(tile)
    var result=path_from(entry,b,start,goal,obstacles)
    if entry!=a and not result.is_empty(): result.insert(0,entry)
    for tile in changed: grid.set_point_solid(tile,false)
    return result

func path_from(a,b,start,goal,obstacles):
    var path=PackedVector2Array()
    # An old save or someone returning from shelter can be just outside the
    # inset kerb. Walk back onto it through a physically clear adjoining cell.
    if not grid.is_point_solid(start):
        path=grid.get_point_path(start,goal)
    var body=preload("res://records/pedestrian_space.gd")
    if not path.is_empty() and path[0].distance_squared_to(a)<.0001: path.remove_at(0)
    if not path.is_empty() and (body.hits(a,path[0],obstacles,.33) or not fixtures.open_span(a,path[0])): path.clear()
    if path.is_empty() and (start!=goal or not fixtures.open_span(a,b)):
        var heading=a.direction_to(b)
        for angle in [0.,.78,-.78,1.57,-1.57,2.36,-2.36,PI]:
            var entry=start+Vector2i(heading.rotated(angle).round())
            if not grid.is_in_boundsv(entry) or grid.is_point_solid(entry): continue
            var at=Vector2(entry)*grid.cell_size
            if body.hits(a,at,obstacles,.33) or not fixtures.open_span(a,at): continue
            path=grid.get_point_path(entry,goal)
            if not path.is_empty(): break
        if path.is_empty(): return path
    if path.is_empty() or not path[-1].is_equal_approx(b): path.append(b)
    var result=PackedVector2Array()
    var anchor=a
    var first=0
    while first<path.size():
        var last=mini(first+15,path.size()-1)
        while last>first:
            if follows_path(path,first,last,anchor) and clear_span(grid,fixtures,anchor,path[last]) and not body.hits(anchor,path[last],obstacles,.33): break
            last-=1
        var next=path[last]
        if not fixtures.open_span(anchor,next):
            # The two grid centres can straddle a jamb more closely than a body.
            var elbow=Vector2(anchor.x,next.y)
            if not open_step(anchor,elbow) or not open_step(elbow,next): elbow=Vector2(next.x,anchor.y)
            if not open_step(anchor,elbow) or not open_step(elbow,next): return PackedVector2Array()
            result.append(elbow)
        result.append(next)
        anchor=next
        first=last+1
    return result

static func follows_path(path,first,last,a):
    # Straighten grid stair-steps without shortcutting a corner or abandoning
    # the pavement that the weighted path deliberately followed.
    var b=path[last]
    for i in range(first,last):
        if path[i].distance_squared_to(Geometry2D.get_closest_point_to_segment(path[i],a,b))>.24: return false
    return true

static func clear_span(grid,fixtures,a,b):
    var cell_size=grid.cell_size.x
    var count=maxi(1,ceili(a.distance_to(b)/(cell_size*.4)))
    var old=Vector2i((a/cell_size).round())
    for i in range(1,count+1):
        var tile=Vector2i((a.lerp(b,float(i)/count)/cell_size).round())
        if tile==old: continue
        if not grid.is_in_boundsv(tile) or grid.is_point_solid(tile): return false
        if tile.x!=old.x and tile.y!=old.y and (grid.is_point_solid(Vector2i(old.x,tile.y)) or grid.is_point_solid(Vector2i(tile.x,old.y))): return false
        old=tile
    return fixtures.open_span(a,b)
