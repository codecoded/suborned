extends SceneTree
# Probe the actual fixed obstacles with the shutter in its starting position.
func _initialize(): call_deferred("run")

func least_radius(city, points):
    var radius = 5.
    var length_m = 0.
    for j in range(1,points.size()):
        var a:Vector2=points[j-1]
        var b:Vector2=points[j]
        var count=ceili(a.distance_to(b)/.10)
        length_m+=a.distance_to(b)
        for n in range(count+1):
            var at=a.lerp(b,float(n)/count)
            while radius>0. and not city.block.clear_at(at,radius):
                radius-=.025
    return [length_m, radius*2.]

# Check the actual batched ironwork. A second instance, a lid left at an old
# coordinate, or a moved solid over the opening must each fail this check.
func service_lids_clear(city) -> bool:
    var kit = preload("res://pavement_kit.gd")
    var sites = kit.SERVICES.data
    var centres = {}
    for site in sites:
        var coord = sites[site].cover
        var at = Vector2(coord[0],coord[1])
        if not city.block.clear_at(at,.62):
            push_error("A solid covers the "+site+" service opening.")
            return false
        centres[site] = at
    var library = kit.LIBRARY.instantiate()
    var reference = library.find_child("PneumaticCover_L0",true,false)
    var faces_per_lid = reference.mesh.get_faces().size()/3
    var reference_uv = reference.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
    var lid_tile = Rect2(reference_uv[0], Vector2.ZERO)
    for point in reference_uv:
        lid_tile = lid_tile.expand(point)
    lid_tile = lid_tile.grow(.0001)
    library.free()
    var counts = {}
    for site in sites:
        counts[site] = 0
    for batch in city.court.find_children("Casting_LOD0","MeshInstance3D",true,false):
        var surface = batch.mesh.surface_get_material(0)
        if surface.get_shader_parameter("stone_courses"):
            continue
        var data = batch.mesh.surface_get_arrays(0)
        var vertices = data[Mesh.ARRAY_VERTEX]
        var uv = data[Mesh.ARRAY_TEX_UV]
        var indices = data[Mesh.ARRAY_INDEX]
        for i in range(0,indices.size(),3):
            var v = indices[i]
            if not lid_tile.has_point(uv[v]):
                continue
            var world = batch.to_global(vertices[v])
            var matched = false
            for site in centres:
                if centres[site].distance_to(Vector2(world.x,world.z)) <= .62:
                    counts[site] += 1
                    matched = true
                    break
            if not matched:
                push_error("Unexpected service lid at "+str(world))
                return false
    for site in counts:
        if counts[site] != faces_per_lid:
            push_error("Expected one complete service lid at "+site+", found "+str(counts[site])+" faces.")
            return false
    print("Two unobstructed service lids verified in the drawn pavement.")
    return true

func platform_beds(city) -> bool:
    var blocks = city.streetscape.get_node_or_null("Booking platform kerb")
    if blocks == null or blocks.mesh.surface_get_material(0) != city.streetscape.materials.slab:
        push_error("The modelled kerb is missing from the booking platform pavement.")
        return false
    var ends = {}
    for vertex in blocks.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        ends[roundi(vertex.x*1000.)] = true
    var mm = ends.keys()
    mm.sort()
    if mm.size() != 40:
        push_error("The twenty kerbstones must each have two cut ends.")
        return false
    for i in range(1,mm.size()):
        var interval = mm[i]-mm[i-1]
        if interval != (1192 if i%2 == 1 else 8):
            push_error("The platform kerb has an incomplete stone or an open bed.")
            return false
    print("Booking kerb: 20 stones, 8 mm beds, ",blocks.mesh.get_faces().size()/3," triangles in the pavement batch.")
    return true

func run():
    if "memory=1" not in OS.get_cmdline_user_args():
        quit(1)
        return
    var city=load("res://street.tscn").instantiate()
    root.add_child(city)
    await process_frame
    var walk=least_radius(city,[Vector2(-16.,-14.3),Vector2(-9.,-14.3),Vector2(-4.,-14.15),Vector2(13.8,-14.15)])
    var doorstep=least_radius(city,[Vector2(-11.72,-15.35),Vector2(-11.72,-19.9),Vector2(-12.,-21.63)])
    var turn=least_radius(city,[Vector2(6.60,-14.45),Vector2(7.60,-16.6),Vector2(8.40,-19.6),city.court.PRESS])
    var west=least_radius(city,[Vector2(-31.,-14.1),Vector2(-25.4,-13.95),Vector2(-20.,-14.1),Vector2(-16.,-14.3)])
    var ok=walk[1]>=2.0 and doorstep[1]>=1.25 and turn[1]>=1.40 and west[1]>=2.0
    ok = ok and not city.block.clear_at(Vector2(-25.4,-18.)) and city.block.clear_at(Vector2(-22.,-18.))
    var lids_ok=service_lids_clear(city)
    var kerb_ok=platform_beds(city)
    print("Fixed clearance, sampled at 10 cm (path length / clear width, m): public ",walk,", post ",doorstep,", goods ",turn,", west ",west)
    if not ok:push_error("The clear public path, threshold or goods turn has been pinched.")
    city.leave_block()
    quit(0 if ok and lids_ok and kerb_ok else 1)
