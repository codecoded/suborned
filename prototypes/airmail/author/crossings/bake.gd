extends SceneTree

# Pack the Unity kit with its original normals and shape. UV2.x selects the surface
# finish, UV2.y is the stud centre's distance from the middle of the crossing.
enum { CHROME, CHARCOAL, RIM, FIGURE, TENS, UNITS, CLOCK, NICKEL, LENS, BEAM, HALO, SPILL }
const FINISH = {"DK_Chrome":CHROME, "DK_Enamel_Charcoal":CHARCOAL, "DK_Signal_RimLens":RIM,
    "DK_Signal_Ring":CLOCK, "DK_Cross_Housing":NICKEL, "DK_Cross_Light":LENS,
    "DK_Cross_Beam":BEAM, "DK_Cross_Halo":HALO}
var parts = {}
var library = Node3D.new()

func _initialize():
    bake.call_deferred()

func bake():
    var args = OS.get_cmdline_user_args()
    var plan = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
    root.add_child(library)
    for tier in ["","_L1"]:
        for part in ["SignalLens","HaloRing","LightDotRow_1"]:
            var name_id = part+tier
            var prefab = load("res://DK_"+name_id+".fbx").instantiate()
            root.add_child(prefab)
            parts[name_id] = prefab
        for i in plan.crossings.size():
            make_site("Crossing%d%s" % [i,tier],tier,plan.crossings[i])
    var scene = PackedScene.new()
    var err = scene.pack(library)
    if err == OK: err = ResourceSaver.save(scene,args[1],ResourceSaver.FLAG_COMPRESS)
    print("Baked ",library.get_child_count()," crossing templates: ",error_string(err))
    quit(0 if err == OK else 1)

func make_site(id,tier,c):
    var span:float = c.span
    var width:float = c.width
    var group = Node3D.new()
    group.name = id
    library.add_child(group)
    group.owner = library
    var surfaces = [SurfaceTool.new(),SurfaceTool.new()]
    for s in surfaces: s.begin(Mesh.PRIMITIVE_TRIANGLES)
    for side in [-1.,1.]:
        var at = c.heads[int(side>0.)]
        var head = Transform3D(Basis(Vector3.UP,PI if side>0 else 0.),Vector3(at[0],0.,at[1]))
        for part in ["SignalLens","HaloRing"]: stamp(surfaces,part+tier,head,span)
        for i in roundi(span):
            var centre = Vector3(side*(width*.5-.13),-.15,i+.5-span*.5)
            if tier:
                for delta in [-.25,.25]:
                    var stud = centre+Vector3(0.,.007,delta)
                    flat_stud(surfaces[0],stud,.17,12,span)
                    flat_stud(surfaces[1],stud-Vector3.UP*.004,.34,13,span)
            else: stamp(surfaces,"LightDotRow_1",Transform3D(Basis(Vector3.UP,-PI*.5),centre),span)
    for i in surfaces.size():
        var mesh_node = MeshInstance3D.new()
        mesh_node.name = "Optics" if i else "Body"
        surfaces[i].index()
        mesh_node.mesh = surfaces[i].commit()
        group.add_child(mesh_node)
        mesh_node.owner = library

    if not tier:
        var shadow = SurfaceTool.new()
        shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
        for at in c.heads: head_shadow(shadow,Vector3(at[0],2.55,at[1]))
        shadow.index()
        var caster = MeshInstance3D.new()
        caster.name = "Shadow"
        caster.mesh = shadow.commit()
        group.add_child(caster)
        caster.owner = library

# Only the suspended housing casts a resolvable shadow. The flush hardware and
# transparent optics would otherwise submit the entire strip to every sun cascade.
func head_shadow(out,centre):
    for i in 12:
        var a = TAU*i/12.
        var b = TAU*(i+1)/12.
        var rim_a = centre+Vector3(cos(a),sin(a),0.)*.47
        var rim_b = centre+Vector3(cos(b),sin(b),0.)*.47
        for p in [rim_b,rim_a,centre+Vector3.BACK*.164,rim_a,rim_b,centre+Vector3.FORWARD*.164]:
            out.set_normal((p-centre).normalized())
            out.add_vertex(p)

# The far stud resolves to a few pixels. Two quads reproduce the lens, nickel and
# spill footprints in the shader while retaining every half-metre centre.
func flat_stud(surface,at,radius,kind,span):
    var address = Vector2(kind,absf(at.z)/(span*.5))
    for p in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)]:
        surface.set_normal(Vector3.UP)
        surface.set_uv(p)
        surface.set_uv2(address)
        surface.add_vertex(at+Vector3(p.x,0.,p.y)*radius)

func stamp(outputs,part,pose,span):
    var prefab = parts[part]
    for node in prefab.find_children("*","MeshInstance3D",true,false):
        var transform = pose * prefab.global_transform.affine_inverse() * node.global_transform
        var normal_basis = transform.basis.inverse().transposed()
        for surface in node.mesh.get_surface_count():
            var mat_name = node.mesh.surface_get_material(surface).resource_name
            var kind
            if mat_name == "DK_Signal_Atlas":
                kind = TENS if "Tens" in String(node.name) else UNITS if "Units" in String(node.name) else FIGURE
            else: kind = FINISH[mat_name]
            var arrays = node.mesh.surface_get_arrays(surface)
            var uv = arrays[Mesh.ARRAY_TEX_UV]
            var indices = arrays[Mesh.ARRAY_INDEX]
            for face in range(0,indices.size(),3):
                var tag = kind
                var first = indices[face]
                if tag == LENS:
                    var mid_v = (uv[first].y+uv[indices[face+1]].y+uv[indices[face+2]].y)/3.
                    if mid_v < -.001: tag = SPILL
                var edge = 0.
                if kind == LENS: edge = absf(pose.origin.z+uv[first].x-.5)/(span*.5)
                var out = outputs[int(tag >= BEAM)]
                for corner in 3:
                    var idx = indices[face+corner]
                    out.set_uv(uv[idx])
                    out.set_uv2(Vector2(tag,edge))
                    out.set_normal((normal_basis*arrays[Mesh.ARRAY_NORMAL][idx]).normalized())
                    out.add_vertex(transform*arrays[Mesh.ARRAY_VERTEX][idx])
