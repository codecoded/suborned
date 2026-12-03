extends RefCounted

const Services=preload("res://records/street_services.gd")
const KIT=preload("res://records/street_machines.glb")
const FINISH=preload("res://records/street_machines.tres")
var bounds={}

func install(host,nav):
    var source=KIT.instantiate()
    var meshes={}
    for n in source.find_children("*","MeshInstance3D",true,false): meshes[String(n.name)]=n.mesh
    source.free()
    var row=Node3D.new()
    row.name="Street machines"
    host.add_child(row)
    for id in Services.SITES:
        var site=Services.SITES[id]
        var floor_y=nav.floor_height(site[1])+.023
        var base=Vector3(site[1].x,floor_y,site[1].y)
        var rect=Services.area(site)
        bounds[id]=AABB(Vector3(rect.position.x,floor_y,rect.position.y),Vector3(rect.size.x,Services.HEIGHT[site[0]],rect.size.y))
        var local_bounds=meshes[site[0]+"Near"].get_aabb().merge(meshes[site[0]+"Play"].get_aabb())
        for tier in ["Near","Play"]:
            var body=MeshInstance3D.new()
            body.name=id+"_"+tier
            body.mesh=meshes[site[0]+tier]
            body.custom_aabb=local_bounds
            body.material_override=FINISH
            body.position=base
            body.rotation.y=deg_to_rad(site[2])
            if tier=="Near": body.visibility_range_end=21.
            else:
                body.visibility_range_begin=21.
                body.visibility_range_end=98.
            row.add_child(body)

func hit(origin,ray,max_distance):
    var selected=""
    var closest=minf(98.,max_distance)
    for id in bounds:
        var box:AABB=bounds[id]
        if origin.distance_squared_to(box.get_center())>10000.:continue
        var at=box.intersects_ray(origin,ray)
        if at!=null and origin.distance_to(at)<closest:
            selected=id
            closest=origin.distance_to(at)
    return selected
