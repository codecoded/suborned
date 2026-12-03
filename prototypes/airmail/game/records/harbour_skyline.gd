extends RefCounted

const SHORE = preload("res://records/outer_harbour.glb")
const PAINT = preload("res://records/skyline_enamel.gdshader")
const CIVIC_PIECES = ["Skylon","LinerBerth"]
const SHORE_PIECES = {"CrownTerminal":"CrownTerminal", "GateDisc":"GateDisc",
    "AvenueArch":"AvenueArch", "Skyport":"HarbourSkyport", "Planetarium":"SphereStation",
    "OceanLiner":"OceanLiner"}
# Heights in metres on land beyond the surveyed streets. The groups leave open
# water and gaps either side of the Crown Avenue gate and the main transit axis.
const EAST_SHORE = [
    ["ShoreMassif",253,-687,103,13],["ShoreMassif",380,-660,145,-16],
    ["NeedleTrio",414,-815,215,34],["ShoreMassif",644,-716,164,-2],
    ["ShoreMassif",815,-561,92,11],["NeedleTrio",898,-698,197,23],
]
const NORTH_SHORE = [
    ["ShoreMassif",-569,-691,103,9],["ShoreMassif",-711,-670,124,-26],
    ["NeedleTrio",-786,-735,255,10],["ShoreMassif",-945,-686,98,14],
    ["ShoreMassif",-102,-712,95,-6],["NeedleTrio",41,-814,164,17],
]
const WEST_SHORE = [
    ["ShoreMassif",-666,-247,79,4],["ShoreMassif",-721,-100,105,-13],
    ["NeedleTrio",-842,-54,188,6],["ShoreMassif",-781,91,89,19],
    ["ShoreMassif",-658,247,101,31],["NeedleTrio",-894,284,219,-25],
]

static func sized(mesh: Mesh, x: float, z: float, height: float, yaw: float) -> Transform3D:
    var bounds = mesh.get_aabb()
    var s = height / bounds.size.y
    return Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)).scaled_local(Vector3.ONE*s),
        Vector3(x,-bounds.position.y*s,z))

static func avenues(world,root):
    var gardens=Node3D.new()
    gardens.name="Quay gardens"
    root.add_child(gardens)
    for piece in ["FanPalm","Cypress"]:
        var mesh: Mesh=world.heritage.meshes[piece]
        var poses=[]
        var rows = [[-440,44,15.,0.,6],[-476,-22,15.,0.,8],[-497,-194,-15.,0.,4],
            [-506,-150,14.,0.,6]] if piece=="FanPalm" else [[-490,-90,0.,12.,10],[-315,-350,15.,0.,7]]
        for row in rows:
            for i in int(row[4]):
                var h = (10.5 if piece=="FanPalm" else 8.2)+sin(i*5.24)*1.25
                poses.append(sized(mesh,row[0]+i*row[2],row[1]+i*row[3],h,71.*i))
        world.heritage.instances(gardens,piece,poses,false)

static func install(world):
    var root = world.group("Outer Harbour")
    var shore = SHORE.instantiate()
    var painted = ShaderMaterial.new()
    painted.shader = PAINT
    painted.set_shader_parameter("finishes", preload("res://records/civic_finishes.jpg"))
    painted.set_shader_parameter("streets", preload("res://assets/arcade_reflection.jpg"))
    var civic = painted.duplicate()
    civic.set_shader_parameter("civic_slots",true)
    for site in world.layout.PLAN.data.landmarks:
        var mesh: Mesh
        var finish = civic
        if site.mesh in CIVIC_PIECES:
            mesh = world.heritage.meshes[site.mesh]
        elif site.mesh in SHORE_PIECES:
            mesh = shore.get_node(SHORE_PIECES[site.mesh]).mesh
            finish = painted
        else:
            continue # Crown Circus has its own walkable clock court.
        var tower = world.model(root,mesh,Vector3.ZERO,Vector3.ONE,0.,finish)
        tower.name = site.id
        tower.transform = sized(mesh,site.at[0],site.at[1],site.height,site.yaw)
        tower.lod_bias = 4.
        if site.mesh=="OceanLiner":
            # The ship's reference includes its submerged hull below the waterline.
            tower.position.y = -.39
        tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for group in [EAST_SHORE,NORTH_SHORE,WEST_SHORE]:
        for name in ["ShoreMassif","NeedleTrio"]:
            var kit = MultiMesh.new()
            kit.transform_format = MultiMesh.TRANSFORM_3D
            kit.mesh = shore.get_node(name).mesh
            var poses = group.filter(func(p): return p[0]==name)
            kit.instance_count = poses.size()
            for i in poses.size():
                var p = poses[i]
                kit.set_instance_transform(i,sized(kit.mesh,p[1],p[2],p[3],p[4]))
            var batch = MultiMeshInstance3D.new()
            batch.multimesh = kit
            batch.material_override = painted
            batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            root.add_child(batch)
    avenues(world,root)
    shore.free()
