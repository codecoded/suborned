extends RefCounted

var lamps = {}

func equipment(w,nav,plan):
    var group = w.group("Civic watch and control posts")
    w.heritage.place(group,"CivicCabinet",nav.place(plan.cabinet),PI*.5)
    w.heritage.place(group,"SquareMast",nav.place(plan.squareMast))
    for key in plan.cameras:
        var post = plan.cameras[key]
        var direction = nav.point(post.target)-nav.point(post.at)
        w.heritage.place(group,"PoleCamera",nav.place(post.at),atan2(direction.x,direction.y))
    var blink = w.paint("circuit_lamp","#69c5ad",.08,.30)
    blink.emission_enabled = true
    blink.emission = Color("#98edd6")
    var lens = SphereMesh.new()
    lens.radius = .112
    lens.height = .224
    lens.radial_segments = 8
    lens.rings = 3
    var stations = {"cabinet":plan.cameras.entrance.at,"bay_panel":plan.cameras.pickup.at,"square_panel":plan.squareMast}
    for id in stations:
        lamps[id] = w.model(group,lens,nav.place(stations[id],2.14)+Vector3(.15,0,.2),Vector3.ONE,0,blink)

func observe(nav,story,person):
    if nav.rooms.at_room(person) != "": return
    var cameras = nav.PLAN.data.cameras
    for key in cameras:
        var station = "cabinet" if key == "entrance" else "bay_panel"
        if story.held.get(station,false) or station in story.recorded_at: continue
        var circuit = cameras[key]
        var look = nav.point(circuit.target)-nav.point(circuit.at)
        var delta = person-nav.point(circuit.at)
        var depth = delta.dot(look.normalized())
        if depth <= 0. or depth >= circuit.reach: continue
        if absf(delta.cross(look.normalized())) < circuit.half_width*depth/circuit.reach:
            story.recorded_at.append(station)
            story.remember("The Records operator logged Popovic at the public steps." if key == "entrance" else "The bay operator logged Popovic beside the official car.")
    if not story.held.get("square_panel",false) and "square_panel" not in story.recorded_at:
        var square_view = person-nav.point(nav.PLAN.data.squareMast)
        if square_view.x>0. and square_view.x<17. and absf(square_view.y)<.65*square_view.x:
            story.recorded_at.append("square_panel")
            story.remember("The square operator entered Popovic in the Fountain Quay log.")
