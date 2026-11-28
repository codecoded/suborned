extends RefCounted


# The press district's roofscape is visible from the elevated street and the
# plan camera. All these fittings join the existing shop material batches.
static func glass_monitor(b, cx: float, cz: float, y: float, length: float):
    var left = cx - length * .5
    var right = cx + length * .5
    b.box(Vector3(cx, y + .12, cz), Vector3(length + .18, .24, 1.44), "iron")
    for side in [-1., 1.]:
        var edge = cz + side * .65
        b.sheet(
            Vector3(left, y + .25, edge),
            Vector3(right, y + .25, edge),
            Vector3(right, y + .74, cz),
            Vector3(left, y + .74, cz),
            "roofglass"
        )
        b.sheet(
            Vector3(left, y + .24, edge),
            Vector3(left, y + .24, cz),
            Vector3(left, y + .74, cz),
            Vector3(left, y + .74, cz),
            "enamel"
        )
        b.sheet(
            Vector3(right, y + .24, edge),
            Vector3(right, y + .24, cz),
            Vector3(right, y + .74, cz),
            Vector3(right, y + .74, cz),
            "enamel"
        )
        for j in 6:
            var x = lerpf(left, right, j / 5.)
            b.beam(Vector3(x, y + .27, edge), Vector3(x, y + .76, cz), .042, "zincrim", 5)
    b.box(Vector3(cx, y + .76, cz), Vector3(length + .10, .10, .12), "enamel")


static func extractor(b, x: float, z: float, y: float):
    b.box(Vector3(x, y + .09, z), Vector3(.98, .18, .98), "enamel")
    b.beam(Vector3(x, y + .15, z), Vector3(x, y + .48, z), .40, "iron", 16)
    for i in range(-3, 4):
        var dz = i * .091
        var half = sqrt(.39 * .39 - dz * dz)
        b.box(Vector3(x, y + .49, z + dz), Vector3(half * 2., .045, .035), "zincrim")


static func shop(b, height: float, depth: float, variant: int):
    var cz = -depth * .5 - .78
    var y = height + .12
    for side in [-1., 1.]:
        b.box(Vector3(0, y + .07, cz + side * (depth + .57) * .5), Vector3(6.0, .17, .105), "enamel")
        b.box(Vector3(side * 2.95, y + .07, cz), Vector3(.105, .17, depth + .57), "enamel")
    if variant % 3 != 2:
        glass_monitor(b, -.46 if variant % 2 else .48, cz, y, 3.18 if variant % 2 else 2.58)
        extractor(b, 2.15 if variant % 2 else -2.03, cz + .17, y)
    else:
        extractor(b, 1.70, cz - .38, y)
        extractor(b, 1.70, cz + .81, y)
        b.box(Vector3(-.70, y + .12, cz), Vector3(2.44, .25, 1.46), "enamel")
        for i in 8:
            b.box(Vector3(-1.72 + i * .29, y + .275, cz), Vector3(.12, .06, 1.35), "zincrim")
