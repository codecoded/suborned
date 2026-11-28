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


static func shop(b, height: float, depth: float, variant: int, trade: String):
    var cz = -depth * .5 - .78
    var y = height + .12
    for side in [-1., 1.]:
        b.box(Vector3(0, y + .07, cz + side * (depth + .57) * .5), Vector3(6.0, .17, .105), "enamel")
        b.box(Vector3(side * 2.95, y + .07, cz), Vector3(.105, .17, depth + .57), "enamel")
    if trade == "FloristBay":
        # The propagation house sits across the shallow florist roof. A barrel
        # of wired glass and a shaded potting shelf set it apart from the market.
        var bar = preload("res://sorting_roof.gd")
        bar.lantern(b,-.70,cz,y,.65,true)
        b.box(Vector3(1.65,y+.23,cz),Vector3(1.18,.38,1.32),"timber")
        for j in 7:
            b.box(Vector3(1.15+j*.16,y+.47,cz),Vector3(.12,.06,1.43),"canvas")
    elif trade == "MarketBay":
        var works = preload("res://sorting_roof.gd")
        works.cowl(b,Vector3(1.29,y,cz-.19),.57,.74)
        if variant % 2 == 0:
            works.cowl(b,Vector3(-.25,y,cz+.11),.35,.56)
        else:
            extractor(b,-1.20,cz+.16,y)
        b.beam(Vector3(-1.84,y+.12,cz-.52),Vector3(.87,y+.12,cz-.52),.086,"zincrim",9)
    elif variant == 0:
        glass_monitor(b,-.55,cz,y,3.46)
    else:
        # One inset hatch and a walking strip give the ticket canopy a quiet roof.
        b.box(Vector3(-.86,y+.11,cz),Vector3(1.88,.22,1.33),"enamel")
        b.box(Vector3(-.86,y+.235,cz),Vector3(1.95,.09,1.41),"roofcap")
        for j in 4:
            b.box(Vector3(.68+j*.40,y+.035,cz+.38),Vector3(.33,.064,.64),"timber")
