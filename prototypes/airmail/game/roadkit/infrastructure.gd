extends RefCounted

const Finishes = preload("res://roadkit/finishes.gd")
const Roads = preload("res://roadkit/harbour.glb")
const Arcades = preload("res://roadkit/arcades.glb")
var materials = Finishes.new()
var spans = []
var cabs = []
var levels

func build(w):
    levels = w.layout.levels
    var street = Roads.instantiate()
    w.add_child(street)
    materials.apply(street,w.finishes.paving)
    var infra = Arcades.instantiate()
    w.add_child(infra)
    materials.apply(infra)
    for node in infra.find_children("*","MeshInstance3D",true,false):
        var id = String(node.name)
        if id.begins_with("Span_"):
            var level = int(id.get_slice("_",1))
            var box=node.get_aabb()
            var height=levels.HEIGHT[level]
            var slab=AABB(Vector3(box.position.x,height-1.04,box.position.z),Vector3(box.size.x,2.12,box.size.z))
            var blockers=[slab]
            for at in levels.PRECINCT.data.piers:
                var pier=Vector3(at[0],height,at[1])
                if slab.has_point(pier):
                    blockers.append(AABB(Vector3(pier.x-.42,0,pier.z-.42),Vector3(.84,height,.84)))
            spans.append([node,level,slab])
            w.occluders.append([node,blockers])
        elif id.begins_with("Pier_") or id.begins_with("Shaft_"):
            w.occluders.append([node,[node.get_aabb().grow(.32)]])
        elif id.begins_with("Canopy_"):
            w.occluders.append([node,[node.get_aabb()]])
            for hall in levels.PRECINCT.data.halls:
                if id!="Canopy_"+hall.name: continue
                var f=hall.rect
                w.letter(node,hall.title,Vector3(f[0]+f[2]*.5,hall.height+.01,f[1]+f[3]+.43),.22,"#ffeed2")
        elif id.begins_with("Front_"):
            w.occluders.append([node,[node.get_aabb()]])
            var key = id.trim_prefix("Front_")
            for front in levels.PRECINCT.data.buildings:
                if front.name!=key: continue
                var f = front.rect
                var signs = {"exchange":"THE EXCHANGE","newsroom":"EVENING POST","clock_hall":"CLOCK HALL","quay_house":"QUAY","records_annex":"ARCHIVE"}
                w.letter(node,signs[key],Vector3(f[0]+f[2]*.5,3.61,f[1]+f[3]+1.13),.29 if f[2]>5 else .19,"#ffeed2")
    var prototype=infra.find_child("CabinCar",true,false)
    for i in levels.lifts.size():
        var n=prototype if i==0 else prototype.duplicate()
        if i: infra.add_child(n)
        n.position=Vector3(levels.lifts[i].at.x,0,levels.lifts[i].at.y)
        cabs.append(n)

func update():
    for i in cabs.size(): cabs[i].position.y = levels.cabins[i].y

func hit(origin,ray):
    var best = INF
    var target = null
    for span in spans:
        if not span[0].visible: continue
        var y = levels.HEIGHT[span[1]]
        var hit_point = Plane(Vector3.UP,y).intersects_ray(origin,ray)
        if hit_point==null: continue
        var p = Vector2(hit_point.x,hit_point.z)
        var box = span[2]
        if not Rect2(box.position.x,box.position.z,box.size.x,box.size.z).has_point(p) or not levels.contains(p,span[1]): continue
        var depth = origin.distance_squared_to(hit_point)
        if depth<best:
            best = depth
            target = [levels.safe_floor(p,span[1]),span[1],sqrt(depth)]
    return target

func lift_under(camera,pos,origin,ray):
    var result = -1
    var nearest = INF
    for i in levels.lifts.size():
        for floor_level in levels.lifts[i].levels:
            var at = levels.lifts[i].at
            var sign_pos = Vector3(at.x+1.59,levels.HEIGHT[int(floor_level)]+1.42,at.y-.74)
            if camera.is_position_behind(sign_pos): continue
            var distance = origin.distance_to(sign_pos)
            var size = clampf(380./distance,9.,29.)
            if camera.unproject_position(sign_pos).distance_to(pos)<size and distance<nearest:
                var over = hit(origin,ray)
                if over!=null and over[2]+1.8<distance: continue
                result=i
                nearest=distance
    return result
