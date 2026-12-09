extends RefCounted

const RIVAL=preload("res://assets/rival.glb")
const BAY_RIVAL=preload("res://assets/rival_d.glb")
const POSTS=preload("res://records/combat/velvet_set.gd").POSTS
const NAMES={"eye_cabinet":"Records camera","eye_bay_panel":"Loading bay camera","eye_square_panel":"Fountain Square camera"}
var markers={}
var occluders=[]

func setup(g):
    for entry in g.world.occluders:
        for box in entry[1]: occluders.append(box)
    for id in POSTS:
        var captain=id=="quay_captain"
        g.people.create(id,RIVAL if captain or id=="quay_lookout" else BAY_RIVAL,g.nav.restore_point(POSTS[id]))
        var ring=g.make_ring(.53 if captain else .43,Color("#df9dbf") if captain else Color("#aa7595"))
        ring.position=g.people.nodes[id].position+Vector3.UP*.045
        markers[id]=ring

func name_for(g,id):
    return NAMES[id] if NAMES.has(id) else g.mission.name_of(id)

func camera_id(id): return id.begins_with("eye_")

func subject(g,id,origin:Vector3=Vector3.INF):
    if camera_id(id):
        var lenses=g.world.streets.lenses[id.trim_prefix("eye_")]
        var nearest:Vector3=lenses[0]
        if origin.is_finite():
            for point:Vector3 in lenses:
                if origin.distance_squared_to(point)<origin.distance_squared_to(nearest): nearest=point
        return nearest
    var y = .70 if g.fire.crew.movement.posture(id)=="down" else 1.12
    return g.people.nodes[id].global_position+Vector3.UP*y

func clear_line(a:Vector3,b:Vector3):
    # Test the same building and deck volumes as the squad visibility system.
    var end=b.move_toward(a,.10)
    for box in occluders:
        if box.intersects_segment(a,end)!=null: return false
    return true

func sees_person(origin:Vector3, feet:Vector3):
    return clear_line(origin, feet+Vector3.UP*1.6) or clear_line(origin, feet+Vector3.UP*1.2)

func at_pointer(g,pos,picked = null):
    var origin=g.camera.project_ray_origin(pos)
    var nearest=""
    var best=INF
    var id=g.pick(pos,true) if picked == null else picked
    if id in g.people.nodes:
        var at=subject(g,id)
        if clear_line(origin,at):
            nearest=id
            best=origin.distance_to(at)
    for station in g.world.streets.lamps:
        var lamp=g.world.streets.lamps[station]
        if not lamp.visible: continue
        for at:Vector3 in [lamp.global_position]+g.world.streets.lenses[station]:
            if g.camera.is_position_behind(at) or origin.distance_to(at)>=best: continue
            var screen=g.camera.unproject_position(at)
            var radius=clampf(screen.distance_to(g.camera.unproject_position(at+Vector3.UP*.32)),8.,24.)
            if pos.distance_to(screen)<=radius and clear_line(origin,at):
                nearest="eye_"+station
                best=origin.distance_to(at)
    return nearest

# Visual misses use the street survey, elevated walking decks and the same massing
# boxes as line of sight. An unobstructed ray has no impact to draw.
func miss_contact(g, start: Vector3, aim: Vector3, reach: float) -> Dictionary:
    var ray := start.direction_to(aim)
    var end := start+ray*reach
    var normal := Vector3.ZERO
    for box: AABB in occluders:
        if box.has_point(start): continue
        var point = box.intersects_segment(start,end)
        if point!=null and start.distance_squared_to(point)>.003:
            end = point
            normal = face_normal(box,end)
    if ray.y >= -.0001: return street_contact(g,start,end,normal)
    var survey = g.world.streets.machines.contacts
    var from_cell := Vector2i((Vector2(start.x,start.z)/4.).floor())
    var to_cell := Vector2i((Vector2(end.x,end.z)/4.).floor())
    var tested := {}
    for x in range(mini(from_cell.x,to_cell.x),maxi(from_cell.x,to_cell.x)+1):
        for z in range(mini(from_cell.y,to_cell.y),maxi(from_cell.y,to_cell.y)+1):
            for idx in survey.cells.get(Vector2i(x,z),[]):
                if tested.has(idx): continue
                tested[idx] = true
                var face = survey.faces[idx]
                var height: float = face[1]
                if height>=start.y or height<=end.y: continue
                var at := start+ray*((height-start.y)/ray.y)
                if Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),face[0]):
                    end = at
                    normal = Vector3.UP
    # The civic streets also have a continuous ground plane. The high floors
    # exist only inside the walkable galleries at their respective elevations.
    for level in g.nav.levels.HEIGHT.size():
        var height := float(g.nav.levels.HEIGHT[level])
        if height>=start.y or height<=end.y: continue
        var at := start+ray*((height-start.y)/ray.y)
        var p := Vector2(at.x,at.z)
        if (level==0 and not g.nav.levels.walk.region_at(p).is_empty()) or (level>0 and g.nav.levels.contains(p,level)):
            end = at
            normal = Vector3.UP
    return street_contact(g,start,end,normal)

func street_contact(g,start,end,normal):
    var prop=g.fire.crew.movement.cover.contact(start,end)
    if prop!=null: return prop
    return {"point":end,"normal":normal}

func face_normal(box: AABB, point: Vector3) -> Vector3:
    var centre := box.get_center()
    var local := point-centre
    var distances := box.size*.5-local.abs()
    var axis := distances.min_axis_index()
    var normal := Vector3.ZERO
    normal[axis] = 1. if local[axis]>0. else -1.
    return normal
