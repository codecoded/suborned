extends RefCounted

# One mesh per material in each small architectural group. Coordinates are local metres.
var host: Node3D
var materials: Dictionary
var tools = {}


func _init(parent: Node3D, finishes: Dictionary):
    host = parent
    materials = finishes


func tool(id: String) -> SurfaceTool:
    if not tools.has(id):
        var st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        st.set_material(materials[id])
        tools[id] = st
    return tools[id]


func box(at: Vector3, size: Vector3, id: String, angle = 0.):
    var b = BoxMesh.new()
    b.size = size
    var piece = timber_board(b, at) if id == "walnut" else b
    tool(id).append_from(piece, 0, Transform3D(Basis(Vector3.UP, angle), at))


func timber_board(box_mesh: BoxMesh, at: Vector3) -> ArrayMesh:
    # Cabinet stiles are cut vertically and long drawer fronts horizontally.
    # The exposed ends share the same atlas and material as the broad faces.
    var size := box_mesh.size
    var along := size.max_axis_index()
    var across := (along+1)%3
    var thick := (along+2)%3
    if size[across] < size[thick]:
        var other := across
        across = thick
        thick = other
    var arrays := box_mesh.get_mesh_arrays()
    var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var cut := fposmod(at.x*.37+at.z*.23,1.)
    var end_scale := minf(150.,minf(94./size[across],62./size[thick]))
    for i in coords.size():
        var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] + size*.5
        var n: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
        var end_grain := absf(n[along])>.92
        var u := p[along]+cut*.91
        var v := p[across if absf(n[thick])>.70 else thick]+cut*.39
        if end_grain:
            u=(p[across]*end_scale+1.+cut*(94.-size[across]*end_scale))/150.
            v=(p[thick]*end_scale+1.+cut*(62.-size[thick]*end_scale))/150.
        coords[i] = Vector2(-1.-u if end_grain else u,-2.-v)
    arrays[Mesh.ARRAY_TEX_UV] = coords
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh


func beam(a: Vector3, b: Vector3, radius: float, id: String, sides = 8):
    var direction = b - a
    var tube = CylinderMesh.new()
    tube.radial_segments = sides
    tube.rings = 0
    tube.height = direction.length()
    tube.top_radius = radius
    tube.bottom_radius = radius
    var tr = Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), (a + b) * .5)
    tool(id).append_from(tube, 0, tr)


func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, id: String, region = Rect2(0, 0, 1, 1)):
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n = (b - a).cross(c - a).normalized()
    var corners = [a, b, c, d]
    var uvs = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
    # Godot's front face is clockwise. The normal faces the observer on the printed side.
    var t = (b - a).normalized()
    for i in range(4):
        st.set_normal(n)
        st.set_tangent(Plane(t, 1.))
        st.set_uv(region.position + uvs[i] * region.size)
        st.add_vertex(corners[i])
    for i in [0, 2, 1] if c == d else [0, 2, 1, 0, 3, 2]:
        st.add_index(i)
    tool(id).append_from(st.commit(), 0, Transform3D.IDENTITY)


func poster(at: Vector3, width: float, height: float, index: int, heading = 0.):
    var side = Vector3.RIGHT.rotated(Vector3.UP, heading) * width * .5
    var up = Vector3.UP * height
    var region = Rect2((index % 2) * .5 + .003, floori(index / 2.) * .5 + .003, .494, .494)
    sheet(at - side, at + side, at + side + up, at - side + up, "print", region)


func finish(shadow_materials: Array = []):
    for id in tools:
        var item = MeshInstance3D.new()
        item.mesh = tools[id].commit()
        item.name = id
        if id not in shadow_materials:
            item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        host.add_child(item)
    tools.clear()
