extends RefCounted

# The low west wing meets the post counter at its east wall. Its round end
# turns pedestrians into the court, with daylight over the sorting benches.
const ORIGIN = Vector2(-15., -26.55)
const BACK = Rect2(-13., 0., 13., 4.)
const ARM = Rect2(-13., 4., 5.2, 3.25)
const NOSE = Vector2(-10.4, 7.25)
const RADIUS = 2.6
const SEGMENTS = 12
const Builder = preload("res://court_builder.gd")


static func point(plan: Vector2, height: float) -> Vector3:
    return Vector3(plan.x, height, plan.y)


static func install(yard):
    var wing = yard.group("West dispatch wing", point(ORIGIN, yard.GROUND))
    var b = Builder.new(wing, yard.mats)
    var outline = PackedVector2Array([Vector2.ZERO, BACK.position])
    # The same polygon supplies the walls, roof and walking boundary.
    for i in range(SEGMENTS + 1):
        var angle = PI * i / SEGMENTS
        outline.append(NOSE + Vector2(-cos(angle), sin(angle)) * RADIUS)
    outline.append(ARM.position + Vector2(ARM.size.x, 0.))
    outline.append(Vector2(0., BACK.end.y))
    for i in outline.size():
        var a = outline[i]
        var end = outline[(i + 1) % outline.size()]
        var near_bow = i >= 2 and i < 2 + SEGMENTS
        wall(b, a, end, 0., 1.02, "brick")
        wall(b, a, end, 1.02, 2.47, "roofglass" if near_bow else "brick")
        wall(b, a, end, 2.47, 3.02, "brick")
        wall(b, a, end, 3.02, 3.27, "enamel")
        wall(b, a, end, 3.27, 3.34, "zincrim")
        if near_bow:
            b.beam(point(a, 1.02), point(a, 2.47), .038, "zincrim", 5)
    var triangles = Geometry2D.triangulate_polygon(outline)
    for i in range(0, triangles.size(), 3):
        var a = point(outline[triangles[i]], 3.34)
        var c = point(outline[triangles[i + 1]], 3.34)
        var d = point(outline[triangles[i + 2]], 3.34)
        # Godot triangulates counterclockwise in XY. Here the plan is XZ.
        b.sheet(a, d, c, c, "roofpan")
    north_lights(b)
    for x in [-5.7, -2.2]:
        b.sheet(Vector3(x - 1.37, .77, 4.025), Vector3(x + 1.37, .77, 4.025),
            Vector3(x + 1.37, 2.46, 4.025), Vector3(x - 1.37, 2.46, 4.025),
            "rooms", Rect2(.005, .005, .49, .49))
        b.box(Vector3(x, .79, 4.14), Vector3(2.87, .11, .36), "zincrim")
    b.box(Vector3(-3.95, 2.62, 4.23), Vector3(6.92, .16, .56), "enamel")
    b.finish(["brick", "roofpan", "roofglass", "enamel", "zincrim"])
    # Rectangular solids are the movement grid's native geometry. Each strip
    # follows one facet of the rounded end so the entrance stays open.
    for rect in [BACK, ARM]:
        yard.city.block.solids.append(Rect2(ORIGIN + rect.position, rect.size))
    for i in range(SEGMENTS):
        var left = outline[2 + i]
        var right = outline[3 + i]
        var depth = (left.y + right.y) * .5 - NOSE.y
        yard.city.block.solids.append(Rect2(ORIGIN + Vector2(left.x, NOSE.y), Vector2(right.x - left.x, depth)))


static func wall(b, a: Vector2, end: Vector2, low: float, high: float, material: String):
    b.sheet(point(a, low), point(end, low), point(end, high), point(a, high), material)


static func north_lights(b):
    var left = -11.95
    var right = -1.05
    for i in 3:
        var z = .47 + 1.03 * i
        var low = 3.39
        var high = 4.04
        var a = Vector3(left, low, z)
        var ridge = Vector3(left, high, z + .33)
        var end = Vector3(left, low, z + .99)
        var span = Vector3(right - left, 0., 0.)
        b.sheet(a, ridge, ridge + span, a + span, "roofglass")
        b.sheet(ridge, end, end + span, ridge + span, "roofpan")
        b.sheet(a, end, ridge, ridge, "enamel")
        b.sheet(a + span, ridge + span, end + span, end + span, "enamel")
        b.beam(ridge, ridge + span, .043, "zincrim", 5)
        for column in range(1, 7):
            var offset = span * column / 7.
            b.beam(a + offset, ridge + offset, .03, "zincrim", 5)
