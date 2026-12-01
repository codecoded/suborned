extends SceneTree
# godot --path <staged Handover> --script <this file> -- --office-review <output>
# Add --floor-film and --write-movie for the portrait tour.
const VIEWS = [
    ["drain",Vector3(-75.0,.016,5.61),2.35,32.,40.],
    ["cafe-play",Vector3(-68.3,.50,-9.8),18.,25.,32.],
    ["civic-plan",Vector3(-58,0.,-12),57.,0.,90.],
    ["orbit-plan",Vector3(59,0.,-19),52.,0.,90.],
    ["exchange",Vector3(-60,9.43,-24.8),15.,26.,48.],
    ["stair",Vector3(-59,14.92,-23),5.2,-105.,36.],
    ["boarding",Vector3(-23.7,24.048,-45.94),2.5,57.,48.],
    ["rail-plan",Vector3(-266,36.,-182),33.,0.,90.],
    ["radio-plan",Vector3(-58,0.,-221),51.,0.,90.],
    ["circus-plan",Vector3(-276,0.,-162),45.,0.,90.],
    ["lido-plan",Vector3(29,0.,117),48.,0.,90.],
    ["pool",Vector3(35.35,.1,113.65),6.1,41.,43.],
    ["zephyr-plan",Vector3(-257,0.,203),52.,0.,90.],
    ["park",Vector3(-277,.1,187.3),8.,24.,46.],
    ["road",Vector3(-72,-.14,9.45),16.,0.,90.],
    ["service",Vector3(-14.1,.05,-34.2),5.3,0.,90.],
    ["records",Vector3(0,.85,-8.33),7.1,18.,54.,"records_door"],
    ["dispatch",Vector3(-15.86,.12,-28.83),5.6,67.,51.,"dispatch_door"],
    ["cafe-room",Vector3(-77,.13,-12.8),7.,0.,90.,"cafe_door"],
    ["civic-close-plan",Vector3(-58,0.,-12),10.,0.,90.],
    ["civic-squad-plan",Vector3(-58,0.,-12),24.,0.,90.],
    ["saloon",Vector3(-260.18,9.48,207.4),3.08,-12.,31.],
]
const FILM = [0,5,6,11,13,16,17,1]
const TICKETS = [
    ["clock-pavilion",Vector3(-50.16,2.44,-3.14),11.6,-48.,12.4],
    ["clock-front",Vector3(-53.50,3.52,-.82),3.80,-22.,5.],
    ["clock-profile",Vector3(-53.50,3.07,-1.14),2.72,-86.,6.5],
    ["clock-rear",Vector3(-53.47,3.30,-1.12),3.70,-126.,8.],
    ["clock-under",Vector3(-53.47,2.96,-1.24),2.28,-76.,-12.],
    ["mounted-map",Vector3(-48.10,1.84,-5.61),3.69,169.,3.5],
]
const QUAY = [
    ["counter",Vector3(-49.65,2.37,-2.97),12.7,5.,13.],
    ["court",Vector3(-50.,1.22,-3.72),18.2,-36.,22.05],
    ["skywalk",Vector3(-36.2,21.,-4.),21.,152.,25.],
    ["concourse-plan",Vector3(-43.8,24.,-1.),57.,0.,90.],
]
const FINISHES = [
    ["clock-profile",Vector3(-53.50,3.07,-1.14),2.72,-86.,6.5],
    ["dial",Vector3(-53.50,4.44,-.76),2.18,-17.,4.],
    ["dial-reverse",Vector3(-53.50,4.44,-.84),2.34,-152.,8.],
    ["pavilion",Vector3(-50.16,2.44,-3.14),11.6,-48.,12.4],
    ["squad",Vector3(-50.,1.22,-3.72),18.2,-36.,22.05],
    ["exchange",Vector3(-67.7,7.1,-29.1),15.5,-19.,12.],
    ["gallery",Vector3(-59.5,10.8,-23.8),21.0,36.,15.],
    ["garden-row",Vector3(-50.5,54.,-83.),84.,27.,9.],
    ["records",Vector3(0,66.,-14.),94.,-37.,12.],
    ["radiogram",Vector3(-56.,22.,-240.),60.,7.,15.],
    ["zephyr",Vector3(-259.,12.,204.),43.,23.,15.],
]
var camera = Camera3D.new()
var game
var frame = 0
var directory: String
var film: bool
var views = VIEWS

func _initialize():
    var args=OS.get_cmdline_user_args()
    directory=args[1]
    film="--floor-film" in args
    if "--ticket-views" in args:
        views=TICKETS
        film=false
    elif "--finish-views" in args:
        views=FINISHES
        film=false
    elif "--quay-views" in args:
        views=QUAY
        film=false
    root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    root.size=Vector2i(720,900) if film else (Vector2i(1080,810) if views==VIEWS else Vector2i(1440,900))
    game=load("res://records/office.tscn").instantiate()
    game.reviewing=true
    root.add_child(game)
    root.add_child(camera)
    camera.far=1100.

func _process(_delta):
    if not game.is_node_ready(): return false
    if frame==0:
        game.silence()
        game.ui.root.hide()
        game.set_process(false)
    var span=67 if film else 10
    var i=floori(float(frame)/span)
    if i >= (FILM.size() if film else views.size()):
        game.leave_office()
        return false
    var row=views[FILM[i] if film else i]
    var title=row[5] if row.size()>5 else ""
    game.nav.rooms.draw_for(title)
    game.world.reading_room.visible=title=="records_door"
    var at:Vector3=row[1]
    var distance:float=row[2]
    if row[4]==90.:
        # A signed-off level is viewed between the walking surface and the
        # storey above it. The selected layer still receives real world shadows.
        camera.projection=Camera3D.PROJECTION_ORTHOGONAL
        camera.size=distance
        camera.near=38.
        camera.look_at_from_position(at+Vector3.UP*41.,at,Vector3.FORWARD)
    else:
        camera.projection=Camera3D.PROJECTION_PERSPECTIVE
        camera.near=.08
        camera.fov=46.
        var progress=(float(frame%span)/(span-1)-.5) if film else 0.
        var yaw=deg_to_rad(row[3]+10.*progress)
        var pitch=deg_to_rad(row[4])
        var offset=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
        camera.look_at_from_position(at+offset*distance*(1.+.06*progress),at,Vector3.UP)
    camera.current=true
    if not film and frame%span==7: save_frame(row[0])
    frame+=1
    return false

func save_frame(id):
    await RenderingServer.frame_post_draw
    var err=root.get_texture().get_image().save_png(directory.path_join(id+".png"))
    if err!=OK: push_error("Could not save floor review at "+id)
