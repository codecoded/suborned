extends RefCounted

# Five 1.2 m granite lengths per booking arch. The joints coincide with the
# granite courses in court_paving.py. The back edge meets the 151 mm slab.
const LEFT = -9.
const RIGHT = 15.
const LENGTH = 1.2
const PROFILE = [
    Vector2(6.45,.154), Vector2(6.47,.164), Vector2(6.943,.164),
    Vector2(6.971,.154), Vector2(6.99,.13), Vector2(6.99,.004)
]


static func point(x: float, profile: Vector2) -> Vector3:
    return Vector3(x, profile.y, profile.x)


static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3):
    var normal = (b-a).cross(c-a).normalized()
    var tangent = (b-a).normalized()
    for v in [a,c,b,a,d,c]:
        st.set_normal(normal)
        st.set_tangent(Plane(tangent,1.))
        st.set_uv(Vector2(v.x, v.z+v.y))
        st.add_vertex(v)


static func build() -> ArrayMesh:
    var st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for stone in roundi((RIGHT-LEFT)/LENGTH):
        var left = LEFT + LENGTH*stone + .004
        var right = LEFT + LENGTH*(stone+1) - .004
        for i in PROFILE.size()-1:
            var a = PROFILE[i]
            var b = PROFILE[i+1]
            quad(st,point(left,a),point(left,b),point(right,b),point(right,a))
            if b.x > a.x:
                var foot_a = Vector2(a.x,.004)
                var foot_b = Vector2(b.x,.004)
                quad(st,point(left,foot_a),point(left,foot_b),point(left,b),point(left,a))
                quad(st,point(right,foot_a),point(right,a),point(right,b),point(right,foot_b))
    st.index()
    return st.commit()
