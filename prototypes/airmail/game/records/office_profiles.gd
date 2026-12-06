extends RefCounted

const PROFILE = preload("res://records/office_profile.gdshader")
var bodies = []
var colours = []
var applied = []

func setup(people):
    for colour in [Color("#99d9cf"),Color("#ffdfa0")]:
        var mat=ShaderMaterial.new()
        mat.shader=PROFILE
        mat.render_priority=6
        mat.set_shader_parameter("edge",colour)
        colours.append(mat)
    for i in 4:
        bodies.append(people.nodes[str(i)].find_children("*","MeshInstance3D",true,false))
        applied.append(null)

func behind(camera,feet,records):
    var chest=feet+Vector3.UP*1.05
    var head=feet+Vector3.UP*1.77
    for entry in records:
        if not entry[0].is_visible_in_tree(): continue
        for box in entry[1]:
            if box.intersects_segment(camera,chest) or box.intersects_segment(camera,head) or box.intersects_segment(camera,feet+Vector3.UP*.22): return true
    return false

func update(g):
    for i in 4:
        var feet=g.people.nodes[str(i)].position
        var mat=null
        if not g.ui.drone.expanded and not g.camera.is_position_behind(feet) and behind(g.camera.position,feet,g.world.occluders):
            mat=colours[int(i==g.active)]
        if mat!=applied[i]:
            for mesh in bodies[i]: mesh.material_overlay=mat
            applied[i]=mat
