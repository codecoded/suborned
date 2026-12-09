extends RefCounted
# Walk-height raster baked from the gameplay meshes. Each bit already includes body clearance.
const DATA = preload("res://records/street_occupancy.json")
const SECTOR = 8.
var patches = []
var sectors = {}
var wider_cells = {}
var step = float(DATA.data.step)

func _init():
    for source in DATA.data.patches:
        var corner = Vector2(source.origin[0], source.origin[1])
        var size = Vector2i(source.size[0], source.size[1])
        var area = Rect2(corner, Vector2(size) * step)
        var patch = {"area":area, "width":size.x, "last_pixel":size-Vector2i.ONE, "bits":Marshalls.base64_to_raw(source.bits)}
        patches.append(patch)
        var low = Vector2i((area.position / SECTOR).floor())
        var high = Vector2i((area.end / SECTOR).floor())
        for x in range(low.x, high.x+1):
            for z in range(low.y, high.y+1):
                var sector = Vector2i(x,z)
                if not sectors.has(sector): sectors[sector] = []
                sectors[sector].append(patch)

func blocked(at: Vector2) -> bool:
    var nearby = sectors.get(Vector2i((at/SECTOR).floor()))
    if nearby == null: return false
    for patch in nearby:
        if not patch.area.has_point(at): continue
        # Subtracting the origin can round an interior point up to the far edge.
        var pixel = Vector2i((at-patch.area.position)/step).min(patch.last_pixel)
        var bit = pixel.x + pixel.y*patch.width
        if patch.bits[bit >> 3] & (1 << (bit & 7)): return true
    return false

func open_span(a: Vector2, b: Vector2) -> bool:
    var start = Vector2i((a / SECTOR).floor())
    if start == Vector2i((b / SECTOR).floor()) and not sectors.has(start): return true
    var count = maxi(1, ceili(a.distance_to(b)/(step*.75)))
    for i in range(1, count+1):
        if blocked(a.lerp(b,float(i)/count)): return false
    return true

func reserve(grid):
    for patch in patches:
        var low = Vector2i((patch.area.position/grid.cell_size).ceil())
        var high = Vector2i((patch.area.end/grid.cell_size).floor())
        var cut = Rect2i(low,high-low+Vector2i.ONE).intersection(grid.region)
        for x in range(cut.position.x,cut.end.x):
            for z in range(cut.position.y,cut.end.y):
                var cell = Vector2i(x,z)
                if blocked(Vector2(cell)*grid.cell_size): grid.set_point_solid(cell,true)


# Wider service chassis use the same bake. The ring dilates a walker's footprint
# by the difference in radii. Coarse navigation reservations are cached per grid and size.
func obstructs(at: Vector2, radius: float) -> bool:
    if blocked(at): return true
    var extra=radius-float(DATA.data.radius)
    if extra<=.015: return false
    var home=Vector2i((at/SECTOR).floor())
    if not sectors.has(home):
        var edge=at.posmod(SECTOR)
        if minf(minf(edge.x,edge.y),minf(SECTOR-edge.x,SECTOR-edge.y))>extra: return false
    for i in 12:
        if blocked(at+Vector2.RIGHT.rotated(i*TAU/12.)*(extra/.966)): return true
    return false

func wide_cells(grid, radius):
    var key=[grid.get_instance_id(),ceili(radius*16.)]
    if wider_cells.has(key): return wider_cells[key]
    var cells=[]
    for patch in patches:
        var bounds=patch.area.grow(radius)
        var low=Vector2i((bounds.position/grid.cell_size).ceil())
        var high=Vector2i((bounds.end/grid.cell_size).floor())
        var cut=Rect2i(low,high-low+Vector2i.ONE).intersection(grid.region)
        for x in range(cut.position.x,cut.end.x):
            for z in range(cut.position.y,cut.end.y):
                var id=Vector2i(x,z)
                var at=Vector2(id)*grid.cell_size
                if not blocked(at) and obstructs(at,key[1]/16.): cells.append(id)
    # Street counters also have solid footprints. A freight porter needs its
    # full turning clearance around them, including on a crowd detour.
    var radius_key=key[1]/16.
    for box in preload("res://records/street_services.gd").footprints():
        var padded=box.grow(radius_key)
        var lo=Vector2i((padded.position/grid.cell_size).ceil())
        var end=Vector2i((padded.end/grid.cell_size).floor())+Vector2i.ONE
        var bounds=Rect2i(lo,end-lo).intersection(grid.region)
        for y in range(bounds.position.y,bounds.end.y):
            for x in range(bounds.position.x,bounds.end.x):
                var at=Vector2(x,y)*grid.cell_size
                if at.distance_squared_to(at.clamp(box.position,box.end))<radius_key*radius_key: cells.append(Vector2i(x,y))
    if radius_key>=.8: cells.append_array(preload("res://records/kerb_clearance.gd").wide_cells(grid,radius_key))
    wider_cells[key]=cells
    return cells
