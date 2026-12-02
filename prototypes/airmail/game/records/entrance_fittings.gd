extends RefCounted

const KIT = preload("res://records/entrance_fittings.glb")
const FINISH = preload("res://records/entrance_fittings.tres")
const LAYOUT = preload("res://records/entrance_fittings.json")
const NEAR_DISTANCE = 30.

static func mount(id, site, plan):
    var p = Vector3.ZERO
    if site.has("place"):
        for quarter in plan.quarters:
            for place in quarter.places:
                if place.name == site.place:
                    p = Vector3(place.at.x,0.,place.at.z)
    else:
        for mass in plan.masses:
            if mass.id != id: continue
            var r=mass.rect
            p = Vector3(r[0]+r[2]*.5,0.,r[1]+r[3]) if site.side=="front" else Vector3(r[0]+r[2],0.,r[1]+r[3]*.5)
            break
    if site.has("terrace"): p.y=plan.terraces[int(site.terrace)].h
    var offset=site.offset
    p+=Vector3(offset[0],offset[1],offset[2])
    return Transform3D(Basis(Vector3.UP,PI*.5 if site.side=="east" else 0.),p)

static func install(harbour, plan) -> ShaderMaterial:
    var source=KIT.instantiate()
    var records_finish=FINISH.duplicate()
    for id in LAYOUT.data:
        var site=LAYOUT.data[id]
        var frontage=harbour.get_node(NodePath(id))
        var frame=mount(id,site,plan)
        var near=source.get_node(NodePath(site.part+"Near")) as MeshInstance3D
        var far=source.get_node(NodePath(site.part+"Far")) as MeshInstance3D
        var bounds=near.get_aabb().merge(far.get_aabb())
        for batch in [near,far]:
            batch.owner=null
            source.remove_child(batch)
            frontage.add_child(batch)
            batch.transform=frame
            batch.custom_aabb=bounds
            batch.material_override=records_finish if id=="records" else FINISH
        # Identical bounds give both levels the same switch distance through a camera turn.
        near.visibility_range_end=NEAR_DISTANCE
        far.visibility_range_begin=NEAR_DISTANCE
        far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        for fitting in site.fixtures:
            if fitting.size()<6: continue
            var receiver=frontage.get_node(NodePath(fitting[5]))
            # Keep this wall's own stone and contact wear, including the two Records piers.
            var surface=receiver.material_override.duplicate()
            var projection=.218 if fitting[0]=="lantern" else .14
            var centre=frame*Vector3(fitting[1],fitting[2],fitting[3]+projection*fitting[4])
            surface.set_shader_parameter("porch_lamp",Vector4(centre.x,centre.y,centre.z,fitting[4]))
            receiver.material_override=surface
    source.free()
    return records_finish
