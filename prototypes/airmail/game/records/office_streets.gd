extends RefCounted

var lamps = {}
var machines=preload("res://records/street_machines.gd").new()
var cabinet=preload("res://records/records_control.gd").new()

func equipment(w,nav,plan):
    machines.install(w,nav)
    preload("res://records/tramworks.gd").install(w)
    var group = w.group("Civic watch and control posts")
    cabinet.install(w,nav)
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

func pick(g,pos,include_cell):
    var nearest = ""
    var best = INF
    var origin=g.camera.project_ray_origin(pos)
    var ray=g.camera.project_ray_normal(pos)
    var cover=g.world.infrastructure.hit(origin,ray)
    var cabinet_hit=cabinet.distance_to_hit(origin,ray,g.world.occluders)
    var limit=INF if cover==null else float(cover[2])
    for id in g.people.nodes.keys()+["car"]+g.nav.controls.keys()+g.L.Rooms.DOORS.keys():
        if id=="cabinet": continue # Pick the casting, not a person-sized capsule on its approach.
        if id.is_valid_int() and not include_cell: continue
        if id == "councillor" and g.mission.phase == "safe": continue
        var world_pos = g.people.nodes[id].position if id in g.people.nodes and g.contact_marker(id)==g.location(id) else g.people.place(g.contact_marker(id))
        if origin.distance_to(world_pos+Vector3.UP)>cabinet_hit+.30: continue
        if not id.is_valid_int() and cover!=null and g.camera.global_position.distance_to(world_pos+Vector3.UP)>cover[2]+1.8: continue
        if g.camera.is_position_behind(world_pos): continue
        var a = g.camera.unproject_position(world_pos+Vector3.UP*.15)
        var b = g.camera.unproject_position(world_pos+Vector3.UP*(1.8 if id != "car" else 1.2))
        var distance = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,a,b))
        if distance < clampf(a.distance_to(b)*.25,11.,34.) and distance < best:
            nearest = id
            best = distance
    if nearest!="": return nearest
    var machine=machines.hit(origin,ray,minf(cabinet_hit,limit))
    if machine!="": return machine
    return "cabinet" if cabinet_hit<limit else ""
