extends RefCounted

const RIVAL=preload("res://assets/rival.glb")
const BAY_RIVAL=preload("res://assets/rival_d.glb")
const POSTS={"quay_lookout":Vector2(-52.,-7.),"bay_lookout":Vector2(9.25,-18.)}
const NAMES={"quay_lookout":"Velvet Set lookout","bay_lookout":"Velvet Set runner",
    "eye_cabinet":"Records camera","eye_bay_panel":"Loading bay camera","eye_square_panel":"Fountain Square camera"}
var markers={}
var occluders=[]

func setup(g):
    for entry in g.world.occluders:
        for box in entry[1]: occluders.append(box)
    for id in POSTS:
        g.people.create(id,RIVAL if id=="quay_lookout" else BAY_RIVAL,g.nav.restore_point(POSTS[id]))
        g.people.nodes[id].rotation.y=-1.08 if id=="quay_lookout" else 1.84
        var ring=g.make_ring(.43,Color("#aa7595"))
        ring.position=g.people.nodes[id].position+Vector3.UP*.045
        markers[id]=ring

func name_for(g,id):
    return NAMES[id] if NAMES.has(id) else g.mission.name_of(id)

func camera_id(id): return id.begins_with("eye_")

func subject(g,id):
    if camera_id(id):
        return g.world.streets.lamps[id.trim_prefix("eye_")].global_position
    return g.people.nodes[id].global_position+Vector3.UP*1.12

func clear_line(a:Vector3,b:Vector3):
    # Test the same building and deck volumes as the squad visibility system.
    var end=b.move_toward(a,.10)
    for box in occluders:
        if box.intersects_segment(a,end)!=null: return false
    return true

func at_pointer(g,pos):
    var origin=g.camera.project_ray_origin(pos)
    var nearest=""
    var best=INF
    var id=g.pick(pos,true)
    if id in g.people.nodes:
        var at=subject(g,id)
        if clear_line(origin,at):
            nearest=id
            best=origin.distance_to(at)
    for station in g.world.streets.lamps:
        var lamp=g.world.streets.lamps[station]
        if not lamp.visible: continue
        var at=lamp.global_position
        if g.camera.is_position_behind(at) or origin.distance_to(at)>=best: continue
        var screen=g.camera.unproject_position(at)
        var radius=clampf(screen.distance_to(g.camera.unproject_position(at+Vector3.UP*.32)),8.,24.)
        if pos.distance_to(screen)<=radius and clear_line(origin,at):
            nearest="eye_"+station
            best=origin.distance_to(at)
    return nearest
