extends SceneTree


# Export the actual fixed architecture, in Godot world axes, for the daylight bake.
func _initialize():
    call_deferred("run")


func run():
    var city = load("res://street.tscn").instantiate()
    root.add_child(city)
    var dest = city.run_options.get("geometry", "")
    if dest.is_empty() or not city.run_options.has("memory"):
        quit(1)
        return
    var file = FileAccess.open(dest, FileAccess.WRITE)
    city.court.detail.set_plan(true)
    city.block.detail.set_plan(true)
    var region = AABB(Vector3(-40, -1, -48), Vector3(85, 33, 65))
    for source in [city.court, city.block]:
        for node in source.find_children("*", "MeshInstance3D", true, false):
            if not node.is_visible_in_tree() or not node.mesh:
                continue
            if (
                source == city.court
                and (
                    city.court.cart.is_ancestor_of(node)
                    or city.court.gate.is_ancestor_of(node)
                    or city.court.market_lid.is_ancestor_of(node)
                )
            ):
                continue
            if not region.intersects(node.global_transform * node.get_aabb()):
                continue
            for surface in node.mesh.get_surface_count():
                var mat = node.mesh.surface_get_material(surface)
                var color = Color(.36, .32, .26)
                if mat is StandardMaterial3D:
                    color = mat.albedo_color.srgb_to_linear()
                    if mat.albedo_texture:
                        color *= .53
                elif mat == city.court.mats.enamel or mat == city.court.mats.livery:
                    color = Color(.07, .19, .17)
                var arrays = node.mesh.surface_get_arrays(surface)
                var vertices: PackedVector3Array = node.global_transform * arrays[Mesh.ARRAY_VERTEX]
                var indices = arrays[Mesh.ARRAY_INDEX]
                var faces = PackedVector3Array()
                if indices == null or indices.is_empty():
                    faces = vertices
                else:
                    faces.resize(indices.size())
                    for i in indices.size():
                        faces[i] = vertices[indices[i]]
                file.store_32(faces.size())
                file.store_buffer(PackedFloat32Array([color.r, color.g, color.b]).to_byte_array())
                file.store_buffer(faces.to_byte_array())
    file.close()
    quit()
