extends SceneTree
# Bake the real illuminated shopfront for parallax-correct reflections in the café terrazzo.
# --resolution 1152x384 -- --office-review <output.jpg>
var game
var camera = Camera3D.new()
var frame = 0

func _initialize():
    game = load("res://records/office.tscn").instantiate()
    root.add_child(game)
    root.add_child(camera)

func _process(_dt):
    frame += 1
    if frame == 1:
        game.silence()
        game.ui.root.hide()
        game.people.hide()
        game.set_process(false)
        for label in game.find_children("*","Label3D",true,false): label.hide()
        game.find_children("*","WorldEnvironment",true,false)[0].environment.adjustment_enabled = false
        var cafe = game.L.HARBOUR.data.cafe
        camera.projection = Camera3D.PROJECTION_ORTHOGONAL
        camera.size = 9.2
        camera.near = .05
        camera.far = 16.
        camera.position = Vector3(cafe.doorX+2.0,4.60,cafe.doorZ+4.)
        camera.look_at(camera.position+Vector3.LEFT)
        camera.current = true
    if frame == 6:
        await RenderingServer.frame_post_draw
        var picture = root.get_texture().get_image()
        picture.resize(768,256,Image.INTERPOLATE_LANCZOS)
        picture.save_jpg(OS.get_cmdline_user_args()[-1],.92)
        game.leave_office()
    return false
