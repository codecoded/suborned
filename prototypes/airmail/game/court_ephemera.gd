extends RefCounted

# Small items settle against counters, drains and loading piers. All use the
# same cutout print sheet. These dimensions are physical metres.
const POST = [
    [0,-11.21,-21.86,.16,.074,18.], [1,-11.57,-21.94,.13,.068,-28.],
    [7,-13.33,-18.41,.148,.110,31.], [2,-8.08,-11.91,.26,.18,-31.],
    [3,-8.39,-12.07,.40,.29,8.], [3,-4.97,-17.82,.32,.24,21.],
    [2,-5.26,-17.35,.24,.15,-15.], [3,-5.75,-17.56,.25,.17,-31.],
    [4,-8.91,-21.41,.19,.12,12.], [5,-8.26,-21.10,.19,.12,-37.],
    [5,-8.62,-21.02,.14,.10,21.], [6,-8.10,-20.83,.46,.36,14.],
    [6,-7.04,-21.24,.34,.30,-23.], [6,-8.80,-21.10,.28,.25,68.]
]
const GOODS = [
    [2,5.09,-17.89,.28,.17,41.], [7,7.78,-21.66,.19,.15,9.],
    [3,8.18,-21.50,.29,.23,-18.], [2,9.68,-21.71,.26,.18,-61.],
    [5,12.62,-12.55,.17,.10,56.], [4,12.83,-12.38,.21,.13,-26.],
    [7,12.64,-11.82,.15,.13,29.], [2,11.66,-20.67,.21,.14,12.]
]
const TRAM = [
    [0,5.22,.54,.14,.07,-18.], [1,7.02,.64,.14,.068,11.],
    [0,2.91,5.93,.15,.074,-55.], [3,-.98,.21,.25,.20,72.]
]


static func install(yard):
    var print_material = StandardMaterial3D.new()
    print_material.albedo_texture = preload("res://assets/court_ephemera.png")
    print_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    print_material.alpha_scissor_threshold = .48
    print_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    print_material.roughness = .89
    place(yard,POST,print_material,"Post and florist")
    place(yard,GOODS,print_material,"Dock")
    place(yard,TRAM,print_material,"Tram stop")


static func place(yard, marks, material, title):
    var surface = SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(material)
    var square = [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]
    for data in marks:
        var id = int(data[0])
        var angle = deg_to_rad(data[5])
        var origin = Vector3(data[1],.166,data[2])
        for j in [0,1,2,0,2,3]:
            var point = square[j]
            var offset = Vector3(point.x*data[3],.0028 if j==2 else 0.,point.y*data[4])
            var texel = (Vector2(id%4,id/4)+(point*.984+Vector2(.5,.5)))/Vector2(4.,2.)
            surface.set_normal(Vector3.UP)
            surface.set_uv(texel)
            surface.add_vertex(origin+offset.rotated(Vector3.UP,angle))
    var batch = MeshInstance3D.new()
    batch.name = title+" paper and leaves"
    batch.mesh = surface.commit()
    batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    batch.visibility_range_end = 54.
    batch.visibility_range_end_margin = 3.
    yard.add_child(batch)
