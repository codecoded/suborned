extends SceneTree
# Film the shipped meshes apart, seated in their joints and in the live street.
class Bench:
    extends Node
    const Kit = preload("res://pavement_kit.gd")
    var stage = Node3D.new()
    var camera = Camera3D.new()
    var meshes = {}
    var pieces = []
    var fittings = []
    var captions = Label.new()
    var city
    var frame = 0
    var proof = ""
    var cast
    var stone

    func mat(albedo, normal, orm):
        var m = StandardMaterial3D.new()
        m.albedo_texture = albedo
        m.normal_enabled = true
        m.normal_texture = normal
        m.normal_scale = .73
        m.roughness_texture = orm
        m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
        m.metallic = 1.
        m.metallic_texture = orm
        m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
        m.ao_enabled = true
        m.ao_texture = orm
        m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
        m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        return m

    func part(id, material, at, yaw):
        var obj = MeshInstance3D.new()
        obj.mesh = meshes[id+"_L0"]
        obj.material_override = material
        stage.add_child(obj)
        obj.position = at
        obj.rotation.y = deg_to_rad(yaw)
        return obj

    func _ready():
        for arg in OS.get_cmdline_user_args():
            if arg.begins_with("proof="): proof=arg.trim_prefix("proof=")
        var library = Kit.LIBRARY.instantiate()
        for ob in library.find_children("*","MeshInstance3D",true,false):
            meshes[String(ob.name)] = ob.mesh
        library.free()
        stone=mat(preload("res://assets/paving_course.jpg"),preload("res://assets/paving_course_n.png"),preload("res://assets/paving_course_orm.png"))
        cast=mat(preload("res://assets/paving_cast.jpg"),preload("res://assets/paving_cast_n.png"),preload("res://assets/paving_cast_orm.png"))
        add_child(stage)
        var world = WorldEnvironment.new()
        var env = Environment.new()
        env.background_mode = Environment.BG_SKY
        env.sky = Sky.new()
        env.sky.sky_material = ProceduralSkyMaterial.new()
        env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
        env.ambient_light_energy = .68
        env.tonemap_mode = Environment.TONE_MAPPER_ACES
        env.ssao_enabled = true
        env.ssao_radius = .35
        world.environment = env
        stage.add_child(world)
        var sun = DirectionalLight3D.new()
        sun.rotation_degrees = Vector3(-37.,-44.,0.)
        sun.light_color = Color("#ffead0")
        sun.light_energy = 1.63
        sun.shadow_enabled = true
        sun.directional_shadow_max_distance = 30.
        stage.add_child(sun)
        var table = MeshInstance3D.new()
        var top = BoxMesh.new()
        top.size=Vector3(120.,.16,120.)
        var coat=StandardMaterial3D.new()
        coat.albedo_color=Color("#777c72")
        coat.roughness=.84
        top.material=coat
        table.mesh=top
        table.position.y=-.122
        stage.add_child(table)
        stage.add_child(camera)
        camera.projection=Camera3D.PROJECTION_ORTHOGONAL
        camera.current=true
        for rec in Kit.LANDING:
            var seated = Vector3(rec[1]-6.,0.,rec[2]-3.38)
            var ob=part(rec[0],stone,seated,rec[3])
            pieces.append([ob,seated])
        # A second bench holds the five fittings at their actual relative scale.
        for entry in [["Swallow",-1.55,7.45],["PneumaticCover",1.30,6.95],["Channel",1.46,8.08],
                ["VaultLights",1.46,8.68],["DoorSaddle",1.42,9.32]]:
            var fitting=part(entry[0],cast,Vector3(entry[1],.001,entry[2]),0.)
            fitting.hide()
            fittings.append(fitting)
        var layer=CanvasLayer.new()
        add_child(layer)
        var badge=PanelContainer.new()
        badge.position=Vector2(25.,23.)
        var skin=StyleBoxFlat.new()
        skin.bg_color=Color(.07,.11,.10,.90)
        skin.set_corner_radius_all(5)
        skin.content_margin_left=15
        skin.content_margin_right=15
        skin.content_margin_top=7
        skin.content_margin_bottom=7
        badge.add_theme_stylebox_override("panel",skin)
        layer.add_child(badge)
        badge.add_child(captions)
        captions.add_theme_font_size_override("font_size",23)
        captions.add_theme_color_override("font_color",Color("#f5ebd5"))

    func point(at,offset,span):
        camera.size=span
        camera.position=at+offset
        camera.look_at(at)

    func still(label):
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg(proof.path_join(label+".jpg"),.94)

    func _process(_delta):
        if frame < 185:
            var t=smoothstep(53.,136.,frame)
            for item in pieces:
                var end:Vector3=item[1]
                item[0].position=end*(1.31-.31*t)+Vector3.UP*.12*(1.-t)
            var drift=smoothstep(0.,184.,frame)
            point(Vector3(0.,0.,.40),Vector3(2.8-drift*2.4,11.,5.7-drift),
                lerpf(9.65,7.88,drift))
            captions.text="Four stone modules  ·  2.4 m grid" if t<.5 else "Straight and quarter-turn bands meet at the joint"
        elif frame < 315:
            if frame==185:
                for item in pieces:item[0].hide()
                for ob in fittings:ob.show()
            var t=smoothstep(185.,314.,frame)
            point(Vector3(-.08,0.,7.89).lerp(Vector3(.18,0.,7.94),t),
                Vector3(1.47-t,8.9,5.-t),lerpf(4.55,3.72,t))
            captions.text="Mosaic, pneumatic cover, drain, vault lights and threshold"
        else:
            if frame==315:
                stage.hide()
                stage.get_child(0).environment=null
                stage.queue_free()
                city=load("res://street.tscn").instantiate()
                add_child(city)
            city.hud.hide()
            var t=smoothstep(315.,469.,frame)
            city.camera.current=true
            city.camera.projection=Camera3D.PROJECTION_PERSPECTIVE
            city.camera.fov=50.
            city.camera.position=Vector3(9.90,7.5,10.64).lerp(Vector3(8.55,4.20,9.10),t)
            city.camera.look_at(Vector3(5.85,.19,2.95))
            captions.text="The same modules at Meridian's booking windows"
        if not proof.is_empty() and frame in [31,155,253,415]:
            still("Kit "+str(frame))
        if frame==470:city.leave_block()
        frame+=1

func _initialize():call_deferred("start")
func start():
    var bench=Bench.new()
    bench.process_priority=100
    root.add_child(bench)
