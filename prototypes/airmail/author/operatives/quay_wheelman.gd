extends SceneTree

# The sedan's dashboard hides the driver below the shoulders. Keep that visible
# section of the original Unity lookout and reuse his live material and atlas.
func _initialize():
    var actor=load("res://assets/rival.glb").instantiate()
    var model:MeshInstance3D=actor.find_children("*","MeshInstance3D",true,false)[0]
    var arrays=model.mesh.surface_get_arrays(0)
    var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    var surface=SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count=0
    for first in range(0,indices.size(),3):
        var triangle=[indices[first],indices[first+1],indices[first+2]]
        if triangle.any(func(index): return vertices[index].y<1.21): continue
        for index in triangle:
            surface.set_uv(arrays[Mesh.ARRAY_TEX_UV][index])
            surface.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
            surface.add_vertex(vertices[index])
        count+=1
    surface.index()
    var mesh=surface.commit()
    var status=ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS)
    print("Wheelman cab mesh: ",count," triangles")
    actor.free()
    quit(status)
