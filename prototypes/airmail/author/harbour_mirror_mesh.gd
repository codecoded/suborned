extends SceneTree
# Bake the lower street architecture and furniture into one surface per visibility sector.
# godot --headless --path <staged game> --script <this file> -- <destination.scn>
func _initialize():
    var city = load("res://records/harbour_city.scn").instantiate()
    var plan = load("res://records/harbour_plan.json").data
    var result = Node3D.new()
    result.name = "Reflected street"
    var material = StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.vertex_color_is_srgb = true
    material.roughness = .68
    var sectors = {}
    for node in city.get_node("city").get_children():
        var id = String(node.name)
        if id.get_slice("_",0) not in ["solid","hardware","window","tower","alloy"]: continue
        var sector = id.substr(id.find("_")+1)
        var arrays = node.mesh.surface_get_arrays(0)
        var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var indices:PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        for i in range(0,indices.size(),3):
            var a=vertices[indices[i]]
            var b=vertices[indices[i+1]]
            var c=vertices[indices[i+2]]
            var centre=(a+b+c)/3.
            if centre.y<.18 or centre.y>46.: continue
            var twice_area=(a-b).cross(c-b).length()
            if twice_area < (.09 if centre.y<3.5 else .94): continue
            var near = false
            for row in plan.regions:
                var r = row.bounds
                if Rect2(r[0],r[1],r[2],r[3]).grow(12.).has_point(Vector2(centre.x,centre.z)):
                    near = true
                    break
            if not near: continue
            if not sectors.has(sector):
                var surface=SurfaceTool.new()
                surface.begin(Mesh.PRIMITIVE_TRIANGLES)
                surface.set_material(material)
                sectors[sector]=surface
            var s:SurfaceTool=sectors[sector]
            for j in 3:
                var k=indices[i+j]
                s.set_color(arrays[Mesh.ARRAY_COLOR][k])
                s.set_normal(arrays[Mesh.ARRAY_NORMAL][k])
                s.add_vertex(vertices[k])
    var triangles = 0
    for sector in sectors:
        var surface:SurfaceTool=sectors[sector]
        surface.index()
        var instance=MeshInstance3D.new()
        instance.mesh=surface.commit(null,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        triangles+=instance.mesh.surface_get_array_index_len(0)/3
        instance.name="Street_"+sector
        instance.layers=1<<17
        instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        instance.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
        result.add_child(instance)
        instance.owner=result
    var packed=PackedScene.new()
    packed.pack(result)
    var error=ResourceSaver.save(packed,OS.get_cmdline_user_args()[-1],ResourceSaver.FLAG_COMPRESS)
    print("REFLECTION GEOMETRY ",triangles," triangles across ",sectors.size()," sectors")
    result.free()
    city.free()
    quit(0 if error==OK else 1)
