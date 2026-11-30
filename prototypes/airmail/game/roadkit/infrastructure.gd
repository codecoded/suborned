extends RefCounted

const Arcades = preload("res://roadkit/arcades.glb")
var cabs = []
var levels

func build(w):
    levels=w.layout.levels
    var old_kit=Arcades.instantiate()
    var prototype=old_kit.find_child("CabinCar",true,false)
    var cab_material=preload("res://roadkit/finishes.gd").new().hardware
    for lift in levels.lifts:
        var cab=prototype.duplicate()
        cab.material_override=cab_material
        w.add_child(cab)
        cab.position=Vector3(lift.at.x,0,lift.at.y)
        cab.rotation.y=lift.yaw
        cabs.append(cab)
        for level in lift.levels:
            var pos=Vector3(lift.sill.x,levels.HEIGHT[level]+1.64,lift.sill.y)
            w.letter(w,lift.name.to_upper(),pos,.13,"#fff0c6",lift.yaw)
    old_kit.free()

func update():
    for i in cabs.size(): cabs[i].position.y=levels.cabins[i].y

func hit(origin,ray):
    var target=null
    for level in range(1,levels.HEIGHT.size()):
        var pt=Plane(Vector3.UP,levels.HEIGHT[level]).intersects_ray(origin,ray)
        if pt==null: continue
        var p=Vector2(pt.x,pt.z)
        if not levels.contains(p,level): continue
        var distance=origin.distance_to(pt)
        if target==null or distance<target[2]: target=[p,level,distance]
    return target

func lift_under(camera,pos,origin,ray):
    var result=-1
    var nearest=INF
    for i in levels.lifts.size():
        var lift=levels.lifts[i]
        for level in lift.levels:
            var sign_pos=Vector3(lift.sill.x,levels.HEIGHT[level]+1.64,lift.sill.y)
            var distance=origin.distance_to(sign_pos)
            if distance>110. or distance>=nearest or camera.is_position_behind(sign_pos): continue
            if camera.unproject_position(sign_pos).distance_to(pos)>=clampf(360./distance,8.,26.): continue
            var deck=hit(origin,ray)
            if deck!=null and deck[2]+1.8<distance: continue
            result=i
            nearest=distance
    return result
