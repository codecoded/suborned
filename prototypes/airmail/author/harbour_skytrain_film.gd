extends SceneTree
# Capture the running Harbour scene with --office-review <folder>. Add --stills
# for three frames per shot, or --fixed-fps 30 --write-movie <file.avi> for motion.
const FPS=30
const SHOTS=[
    ["Driving end",2.9,46.1,true,Vector3(-6.6,3.32,18.6),Vector3(-5.85,2.96,17.75),Vector3(0,1.19,8.9),Vector3(0,1.13,9.35),38.],
    ["Coach lettering",3.2,45.1,true,Vector3(-4.94,1.4,3.19),Vector3(-4.8,1.30,2.70),Vector3(-1.36,.96,1.39),Vector3(-1.36,.96,1.25),43.],
    ["Carriages",3.0,45.9,true,Vector3(20.4,3.38,11.8),Vector3(20.,3.14,12.6),Vector3(0,1.06,.45),Vector3(0,1.04,1.),41.],
    ["West curve",3.4,46.25,true,Vector3(-12,3.65,21.8),Vector3(-11.2,3.16,19.8),Vector3(0,1.22,4.4),Vector3(0,1.18,4.9),39.],
    ["Viaduct",3.7,19.65,false,Vector3(77,5.3,42),Vector3(72.6,5.65,43),Vector3(47,18.4,22),Vector3(44,18.7,25),44.],
    ["Rocket Market",4.0,29.5,false,Vector3(-35,31.4,46),Vector3(-38,30.3,46.2),Vector3(-52,26.8,28.5),Vector3(-55,26.75,28.6),43.],
    ["Platform",3.45,32.8,false,Vector3(-53.5,25.62,26.4),Vector3(-53.15,25.63,26.0),Vector3(-47.4,25.33,32.5),Vector3(-47.6,25.35,32.6),53.],
    ["Clock Hall",3.5,3.75,false,Vector3(-8.4,44.2,-64.5),Vector3(-7.1,45.3,-67.0),Vector3(-26,38.65,-49.4),Vector3(-27,38.3,-48.9),40.],
]
var game
var train
var eye:Camera3D
var output:String
var stills:=false
var frame:=0
var shot_index:=0

func _initialize():
    var args=OS.get_cmdline_user_args()
    var i=args.find("--office-review")
    if i<0 or i+1>=args.size():
        push_error("Supply --office-review and a capture folder.")
        quit(1)
        return
    output=args[i+1]
    stills="--stills" in args
    root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    game=load("res://records/office.tscn").instantiate()
    root.add_child(game)

func prepare():
    game.silence()
    game.set_process(false)
    game.ui.root.hide()
    for marker in [game.ring,game.destination,game.hover,game.docket]+game.contact_tags.values():marker.hide()
    for agent in game.profiles.bodies:
        for mesh in agent:mesh.material_overlay=null
    eye=game.camera
    eye.near=.15
    eye.far=1800.
    root.msaa_3d=Viewport.MSAA_4X
    RenderingServer.directional_shadow_atlas_set_size(8192,true)
    var sun:DirectionalLight3D=game.world.find_children("*","DirectionalLight3D",true,false)[0]
    sun.directional_shadow_max_distance=200.
    sun.directional_shadow_split_1=.065
    sun.directional_shadow_split_2=.21
    sun.directional_shadow_split_3=.5
    train=game.world.rail.trains[0]

func _process(_dt):
    if not game.is_node_ready():return false
    if not eye:prepare()
    if shot_index>=SHOTS.size():
        quit()
        return false
    var shot=SHOTS[shot_index]
    var count=3 if stills else roundi(shot[1]*FPS)
    var u=float(frame)/maxi(count-1,1)
    var travel=u*u*(3.-2.*u)
    var moment=shot[2]+u*shot[1]
    var rail=game.world.rail
    game.advance(1./FPS)
    game.people.update_crowd(1./FPS,game.mission.clock)
    game.world.street_time(game.mission.clock)
    rail.advance(moment)
    var basis=Transform3D.IDENTITY
    if shot[3]:
        var lead:Vector3=rail.pose(train.line,train.distance+3.8)
        var rear:Vector3=rail.pose(train.line,train.distance-3.8)
        basis=Transform3D(Basis(Vector3.UP,atan2(lead.x-rear.x,lead.z-rear.z)),train.cars[1].position)
    eye.look_at_from_position(basis*shot[4].lerp(shot[5],travel),basis*shot[6].lerp(shot[7],travel),Vector3.UP)
    eye.fov=shot[8]
    rail.advance(moment)
    if stills: capture("%02d-%d"%[shot_index,frame])
    frame+=1
    if frame>=count:
        shot_index+=1
        frame=0
    return false

func capture(label):
    await RenderingServer.frame_post_draw
    var error=root.get_texture().get_image().save_jpg(output.path_join(label+".jpg"),.96)
    if error!=OK:
        push_error("Could not save "+label)
        quit(1)
