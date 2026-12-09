extends RefCounted

var lamps = {}
var lenses = {}
var coverage = {}
const CAMERA_NAMES = {"cabinet":"Records entrance camera","bay_panel":"Pickup camera","square_panel":"Fountain Square mast"}
var machines=preload("res://records/street_machines.gd").new()
var cabinet=preload("res://records/records_control.gd").new()

func equipment(w,nav,plan):
    machines.install(w,nav)
    preload("res://records/tramworks.gd").install(w)
    var group = w.group("Civic watch and control posts")
    cabinet.install(w,nav)
    var mast_at = nav.HARBOUR.data.squareMast
    var mast=w.heritage.place(group,"SquareMast",nav.place(mast_at),deg_to_rad(plan.squareOptics.yaw))
    # Optical faces on the original three-headed Unity mast and the single pole camera.
    lenses["square_panel"] = [mast.to_global(Vector3(-1.04,7.65,0.)),
        mast.to_global(Vector3(.52,7.65,.90)),mast.to_global(Vector3(-.52,7.65,.90))]
    coverage["square_panel"] = []
    for lens in lenses.square_panel:
        var offset = lens - mast.global_position
        coverage.square_panel.append({"at":lens, "direction":Vector2(offset.x,offset.z).normalized(),
            "reach":plan.squareOptics.reach,"slope":plan.squareOptics.slope})
    for key in plan.cameras:
        var post = plan.cameras[key]
        var direction = nav.point(post.target)-nav.point(post.at)
        var pole=w.heritage.place(group,"PoleCamera",nav.place(post.at),atan2(direction.x,direction.y))
        var id = "cabinet" if key=="entrance" else "bay_panel"
        var lens_at = pole.to_global(Vector3(0.,2.77,.76))
        lenses[id]=[lens_at]
        coverage[id]=[{"at":lens_at,"direction":direction.normalized(),"reach":post.reach,"slope":post.half_width/post.reach}]
    var blink = w.paint("circuit_lamp","#69c5ad",.08,.30)
    blink.emission_enabled = true
    blink.emission = Color("#98edd6")
    var lens = SphereMesh.new()
    lens.radius = .112
    lens.height = .224
    lens.radial_segments = 8
    lens.rings = 3
    var stations = {"cabinet":plan.cameras.entrance.at,"bay_panel":plan.cameras.pickup.at,"square_panel":mast_at}
    for id in stations:
        lamps[id] = w.model(group,lens,nav.place(stations[id],2.14)+Vector3(.15,0,.2),Vector3.ONE,0,blink)

func watching(g, station, feet):
    if g.mission.held.get(station,false): return false
    for head in coverage[station]:
        var delta = Vector2(feet.x-head.at.x, feet.z-head.at.z)
        var depth = delta.dot(head.direction)
        if depth <= 0. or depth > head.reach or absf(delta.cross(head.direction)) > depth*head.slope: continue
        if g.fire.targets.sees_person(head.at, feet): return true
    return false

func visible_camera_at(g, agent):
    var feet = g.people.nodes[str(agent)].global_position
    var reach = g.mission.lead_range("watch",agent)
    var eye = feet+Vector3.UP*1.6
    for station in coverage:
        if not watching(g,station,feet): continue
        for lens in lenses[station]:
            if eye.distance_squared_to(lens) <= reach*reach and g.fire.targets.clear_line(eye,lens):
                return CAMERA_NAMES[station]
    return ""

func observe(g, feet):
    if g.nav.rooms.at_room(Vector2(feet.x,feet.z)) != "" and feet.y < 2.: return
    for station in coverage:
        if station in g.mission.recorded_at or not watching(g,station,feet): continue
        g.mission.recorded_at.append(station)
        g.mission.remember("The operator logged Popovic on the %s." % CAMERA_NAMES[station].to_lower())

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
        if id in g.people.nodes and not g.people.nodes[id].visible: continue
        if id in g.fire.targets.POSTS and not g.fire.crew.hostile(id): continue
        if id.is_valid_int() and not include_cell: continue
        if id == "councillor" and g.mission.phase == "safe": continue
        var world_pos = g.people.nodes[id].position if id in g.people.nodes and g.contact_marker(id)==g.location(id) else g.people.place(g.contact_marker(id))
        if g.world.records_hall.inside and id!="records_door":
            if id not in g.people.nodes or absf(world_pos.y-g.camera_height)>2.45: continue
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

func hover_contact(g):
    var pos=g.get_viewport().get_mouse_position()
    if g.orbit.dragged or g.orbit.modal_open(g) or g.get_viewport().gui_get_hovered_control()!=null:
        g.hover.hide()
        return
    var id=g.pick(pos,true)
    var holding=g.orbit.target!="" and g.orbit.button!=0 and not g.orbit.target.is_valid_int()
    if holding: id=g.orbit.target
    elif id=="" and g.fire.selected().any(func(who): return g.fire.fighters[who].armed):
        id=g.fire.targets.at_pointer(g,pos)
    if id=="" and g.vertical.hover_lift(g): return
    g.hover.visible=id!=""
    if not g.hover.visible: return
    if g.fire.targets.camera_id(id): g.hover.position=g.fire.targets.subject(g,id)+Vector3.UP*.36
    else: g.hover.position=(g.people.nodes[id].position if id in g.people.nodes else g.people.place(g.location(id)))+Vector3.UP*2.12
    if id in g.L.Rooms.DOORS:
        g.hover.text=("Leave " if g.nav.rooms.at_room(g.location(str(g.active)))==id else "Enter ")+g.L.Rooms.TITLES[id]
        return
    g.hover.text=g.L.CREW[int(id)] if id.is_valid_int() else g.ui.orders.title_for(id)
    if holding:
        var seconds=(Time.get_ticks_msec()-g.orbit.pressed_at)*.001
        var firing=g.orbit.secondary
        if seconds>.15 and firing and g.fire.available(id):
            var threshold=g.fire.CIVILIAN_HOLD if g.fire.civilian(id) else g.fire.HOLD
            g.hover.text+=(" · release to fire" if seconds>=threshold else " · hold to fire")+"\n"+g.fire.report_cost()
        elif seconds>.15 and not firing: g.hover.text+=" · release for orders" if seconds>=g.fire.HOLD else " · hold for orders"
    elif not id.is_valid_int():
        var verb = g.ui.orders.primary(id)[1]
        if verb=="Fire" and not g.fire.selected().any(func(who): return g.fire.fighters[who].armed): verb = "Orders"
        g.hover.text = verb+"  ·  "+g.hover.text

func approach_pad(id,agent,stand,nav):
    if id=="cabinet" and agent!=2:
        var yaw=cabinet.service.body.rotation.y
        var side=Vector2(sin(yaw),cos(yaw)).orthogonal()*.96
        for pad in [stand+side,stand-side]:
            if nav.clear(pad): return pad
    return stand
