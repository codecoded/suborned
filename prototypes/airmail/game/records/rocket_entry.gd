extends RefCounted

# The flats above Rocket Market have their own entrance on the rear lane.
# The pedestrian turns in from the east and reaches the door behind the return.
const SITE = "Rocket West entrance"
const DOORSTEP = Vector2(-81.04, 33.63)
const WALLS = [Rect2(-82., 33.05, .20, 2.57), Rect2(-81.8, 35.42, 3.15, .20)]
const CLEARANCE = .30

static func serves(address):
    return address == "home-rocket-west" or ("lantern-market-" in address and address.ends_with("-home"))

static func reserve(grid, bounds):
    if not bounds.has_point(DOORSTEP): return
    for wall in WALLS:
        var padded = wall.grow(CLEARANCE)
        var lo = Vector2i((padded.position/grid.cell_size).ceil())
        var hi = Vector2i((padded.end/grid.cell_size).floor())
        grid.fill_solid_region(Rect2i(lo, hi-lo+Vector2i.ONE), true)

static func build(world):
    var entry = world.group(SITE)
    var kit = preload("res://court_builder.gd").new(entry, world.finishes)
    for wall in WALLS:
        var p = wall.get_center()
        kit.box(Vector3(p.x, 1.31, p.y), Vector3(wall.size.x, 2.62, wall.size.y), "stone")
    kit.box(Vector3(-80.30, 2.69, 34.33), Vector3(3.64, .18, 2.81), "ivory")
    kit.box(Vector3(-80.30, 2.57, 35.62), Vector3(3.65, .08, .12), "brass")
    kit.box(Vector3(DOORSTEP.x, 1.14, 33.09), Vector3(1.38, 2.28, .10), "dark")
    kit.box(Vector3(DOORSTEP.x, 1.085, 33.15), Vector3(1.18, 2.17, .055), "walnut")
    kit.box(Vector3(DOORSTEP.x+.40, 1.03, 33.20), Vector3(.035, .29, .07), "brass")
    kit.box(Vector3(-80.3, 1.78, 35.64), Vector3(2.36, .40, .07), "dark")
    kit.finish(["stone","ivory"])
    var sign = world.letter(entry, "ROCKET WEST   •   FLATS", Vector3(-80.3, 1.78, 35.685), .14, "#ffdd9a")
    sign.visibility_range_end = 40.
