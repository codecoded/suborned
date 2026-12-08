extends SceneTree
## Export the same skeleton and morph poses that Godot sends to the renderer.
## Blender's offline mesh intersection check consumes these files before export.
var directory: String

func _initialize():
    directory=OS.get_cmdline_user_args()[0]
    call_deferred("sample")

func save_bytes(path:String, bytes:PackedByteArray):
    var file=FileAccess.open(directory.path_join(path),FileAccess.WRITE)
    file.store_buffer(bytes)

func bind_actor(person) -> Dictionary:
    var part:MeshInstance3D
    for child in person.model.find_children("*","MeshInstance3D",true,false):
        if child.is_visible_in_tree() and child.skin and child.skin.get_bind_count()>20 and child.name!="FixerPonytail":
            part=child
            break
    assert(part!=null)
    var tag=String(person.model.name)
    var arrays=part.mesh.surface_get_arrays(0)
    for entry in [["positions",Mesh.ARRAY_VERTEX],["triangles",Mesh.ARRAY_INDEX],["joints",Mesh.ARRAY_BONES],["weights",Mesh.ARRAY_WEIGHTS]]:
        save_bytes(tag+"."+entry[0],arrays[entry[1]].to_byte_array())
    var slots=[]
    var names=[]
    var binds=[]
    for i in part.skin.get_bind_count():
        var bone=part.skin.get_bind_name(i)
        slots.append(person.rig.find_bone(bone))
        names.append(bone)
        binds.append(part.skin.get_bind_pose(i))
    var morphs=part.mesh.surface_get_blend_shape_arrays(0)
    for i in morphs.size():
        save_bytes(tag+".shape"+str(i),morphs[i][Mesh.ARRAY_VERTEX].to_byte_array())
    var stream=FileAccess.open(directory.path_join(tag+".pose"),FileAccess.WRITE)
    return {"person":person,"part":part,"slots":slots,"binds":binds,"file":stream,
        "description":{"name":tag,"bones":names,"morphs":morphs.size()}}

func sample():
    var stage=load("res://docket/stage.tscn").instantiate()
    root.add_child(stage)
    var cast=stage.cast
    var people=[]
    var cast_list=[]
    for person in [cast.fixer,cast.clerk,cast.porter,cast.driver]:
        var actor=bind_actor(person)
        people.append(actor)
        cast_list.append(actor.description)
    var frames=roundi(cast.LENGTH*30.)+1
    for frame in frames:
        cast.show(frame/30.)
        for actor in people:
            var rig=actor.person.rig
            var transforms=PackedVector3Array()
            for j in actor.slots.size():
                var t=rig.global_transform*rig.get_bone_global_pose(actor.slots[j])*actor.binds[j]
                transforms.append(t.basis.x)
                transforms.append(t.basis.y)
                transforms.append(t.basis.z)
                transforms.append(t.origin)
            actor.file.store_buffer(transforms.to_byte_array())
            for j in actor.description.morphs:
                actor.file.store_float(actor.part.get_blend_shape_value(j))
    var manifest=FileAccess.open(directory.path_join("cast.json"),FileAccess.WRITE)
    manifest.store_string(JSON.stringify({"actors":cast_list,"frames":frames,"fps":30}))
    quit()
