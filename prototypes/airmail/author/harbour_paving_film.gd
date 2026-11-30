extends SceneTree
# Matched pavement survey. Orthographic lenses sit below the next public deck.
# godot --script <this file> -- --office-review <directory> [--stills]

const SHOTS = [
    # Name, focus on the finished surface, horizontal field width or lens distance, yaw, elevation.
    ["squad", Vector3(-62.6,.36,-12.8), 20., 62., 38.],
    ["cafe-apron", Vector3(-67.7,.04,-15.), 12., 0., 90.],
    ["fountain-court", Vector3(-58.7,.04,-13.6), 34., 0., 90.],
    ["civic-plan", Vector3(-59.,.04,-14.), 72., 0., 90.],
    ["records-steps", Vector3(-.2,.65,-.15), 10., -32., 46.],
    ["dispatch", Vector3(-11.15,.02,-31.), 9.7, 0., 90.],
    ["crossing", Vector3(-34.4,.02,-14.), 9.2, 0., 90.],
    ["market", Vector3(-78.2,1.2,24.3), 15., -160., 46.],
    ["gallery", Vector3(-53.0,9.43,-24.8), 13., 0., 90.],
    ["palm-house", Vector3(56.,.02,-21.), 14., 0., 90.],
]
var game
var camera = Camera3D.new()
var frame = 0
var output = ""
var stills = false

func _initialize():
    var args = OS.get_cmdline_user_args()
    output = args[args.find("--office-review")+1]
    stills = "--stills" in args
    game = load("res://records/office.tscn").instantiate()
    root.add_child(game)
    root.add_child(camera)
    camera.near = .08
    camera.far = 1050.

func _process(_dt):
    if frame == 0: game.silence()
    var hold = 5 if stills else 81
    var index = frame / hold
    if index >= SHOTS.size():
        game.leave_office()
        return false
    var shot = SHOTS[index]
    var t = 0. if stills else sin((float(frame % hold)/(hold-1)-.5)*PI)
    var target: Vector3 = shot[1]
    var width: float = shot[2]
    var pitch = deg_to_rad(shot[4])
    var yaw = deg_to_rad(shot[3]+t*4.)
    if shot[4] == 90.:
        camera.projection = Camera3D.PROJECTION_ORTHOGONAL
        camera.size = width * root.size.y/root.size.x * (1.-.035*t)
        camera.position = target + Vector3(t*.35,7.7,0.)
        camera.rotation = Vector3(-PI*.5,0.,0.)
    else:
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        camera.fov = 48.
        camera.position = target+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*width
        camera.look_at(target)
    camera.current = true
    game.ui.root.hide()
    if frame % hold == hold / 2:
        capture(shot[0])
    frame += 1
    return false

func capture(title):
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(output+"/"+title+".png")
