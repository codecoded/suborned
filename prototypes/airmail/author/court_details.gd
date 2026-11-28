extends SceneTree
# Each camera faces the person or equipment that caused the marks in the stone.
class Walk:
    extends Node
    var city
    var frame = 0
    var proof=""
    var title = Label.new()
    const SHOTS = [
        ["Across the public walk",Vector3(-14.15,2.28,-14.30),Vector3(-11.26,2.13,-14.30),Vector3(-.80,1.52,-15.14),57.],
        ["The Evening Post queue",Vector3(-10.03,2.90,-17.85),Vector3(-10.37,2.41,-18.88),Vector3(-11.46,.31,-21.37),53.],
        ["The florist’s drain",Vector3(-6.40,2.59,-17.55),Vector3(-6.61,1.99,-18.92),Vector3(-8.22,.27,-21.31),53.],
        ["Ink at the bindery",Vector3(-7.97,2.26,-15.24),Vector3(-7.21,1.73,-15.73),Vector3(-5.51,.23,-17.19),52.],
        ["The receiving door",Vector3(6.31,3.44,-15.53),Vector3(7.31,2.85,-17.07),Vector3(10.00,.48,-20.68),52.],
        ["Watch the cell from above",Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,50.]
    ]
    func _ready():
        for arg in OS.get_cmdline_user_args():
            if arg.begins_with("proof="):proof=arg.trim_prefix("proof=")
        var layer=CanvasLayer.new()
        add_child(layer)
        var badge=PanelContainer.new()
        var skin=StyleBoxFlat.new()
        skin.bg_color=Color(.07,.11,.10,.87)
        skin.set_corner_radius_all(5)
        skin.content_margin_left=15
        skin.content_margin_right=15
        skin.content_margin_top=7
        skin.content_margin_bottom=7
        badge.position=Vector2(25.,23.)
        badge.add_theme_stylebox_override("panel",skin)
        layer.add_child(badge)
        badge.add_child(title)
        title.add_theme_font_size_override("font_size",23)
        title.add_theme_color_override("font_color",Color("#f5ebd5"))
    func still(label):
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg(proof.path_join(label+".jpg"),.94)
    func _process(_delta):
        var index = mini(frame/90,5)
        var shot = SHOTS[index]
        var t = smoothstep(0.,89.,frame%90)
        title.text = shot[0]
        city.hud.hide()
        if frame==45 or frame==165:
            city.cell.select_member(-1)
            city.cell.issue(Vector2(-5.8,-14.1) if frame==45 else Vector2(6.2,-14.2))
        if index<5:
            city.iso=false
            city.camera.projection=Camera3D.PROJECTION_PERSPECTIVE
            city.camera.fov=shot[4]
            city.camera.position=shot[1].lerp(shot[2],t)
            city.camera.look_at(shot[3])
        else:
            var p=city.guide.position
            city.guide.position=Vector3(-5.1+6.8*t,.165,-16.34)
            city.iso=true
            city.zoom=15.4
            city.yaw=lerpf(-1.12,-.91,t)
            city.update_camera()
            city.guide.position=p
        if not proof.is_empty() and frame%90==48:still(shot[0])
        if frame==535:city.leave_block()
        frame+=1
func _initialize():call_deferred("start")
func start():
    var city=load("res://street.tscn").instantiate()
    root.add_child(city)
    var walker=Walk.new()
    walker.city=city
    walker.process_priority=100
    root.add_child(walker)
