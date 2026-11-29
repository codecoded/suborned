extends SceneTree
# Run the same move order, simulation ticks and camera positions on two staged builds.
# With --write-movie and --fixed-fps 30, the review is repeatable even below capture rate.
var city
var camera := Camera3D.new()
var frame := 0
var out := ""
var collecting := false

func _initialize():
    seed(1947)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("out="): out = arg.trim_prefix("out=")
        if arg=="stills": collecting = true
    city = load("res://records/office.tscn").instantiate()
    root.add_child(city)
    root.add_child(camera)
    camera.fov = 52.
    camera.far = city.camera.far

func view(from, to):
    camera.current=true
    camera.position=from
    camera.look_at(to,Vector3.UP)

func frame_grab(label):
    if not collecting: return
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(out+"/"+label+".png")

func _process(_dt):
    if not city.is_node_ready(): return false
    frame += 1
    if frame==1:
        city.select(-1,false)
        city.ui.root.hide()
        city.dist=21.
    if frame<110:
        var t=smoothstep(0.,1.,frame/110.)
        view(Vector3(-54.,6.3,-.7).lerp(Vector3(-58.,4.48,-2.7),t),Vector3(-74.,2.12,-15.8))
        if frame==68: frame_grab("cafe-front")
    if frame==90:
        if not city.move_to(Vector2(0,.68)):
            push_error("Could not issue the street walk")
            quit(2)
    if frame>=110 and frame<240:
        var t=smoothstep(0.,1.,(frame-110.)/130.)
        view(Vector3(-49.,11.6,-1.8).lerp(Vector3(-48.5,8.8,-3.),t),Vector3(-61.,1.,-14.))
        if frame==165: frame_grab("fountain")
    if frame==240:
        city.camera.current=true
        city.pitch=deg_to_rad(30.)
        city.yaw=deg_to_rad(9.)
        city.camera_at(1.)
    if frame==320: frame_grab("squad")
    # The walk continuously runs underneath both architectural views.
    if frame>=440 and frame<550:
        var t=smoothstep(0.,1.,(frame-440.)/110.)
        view(Vector3(-10.,7.,13.8).lerp(Vector3(-8.8,6.2,10.4),t),Vector3(0.,4.85,-4.6))
        if frame==522: frame_grab("records-door")
    if frame>=550 and frame<663:
        var t=smoothstep(0.,1.,(frame-550.)/113.)
        view(Vector3(9.2,19.1,10.8).lerp(Vector3(6.3,16.7,11.),t),Vector3(-.8,1.05,-.4))
        if frame==610: frame_grab("records-steps")
    if frame>=663 and frame<765:
        var t=smoothstep(0.,1.,(frame-663.)/125.)
        view(Vector3(-8.4,3.6,11.8).lerp(Vector3(-8.8,3.2,12.8),t),Vector3(-.1,6.85,-7.3).lerp(Vector3(-.1,13.8,-8.4),t))
        if frame==700: frame_grab("doorway")
    if frame>=765:
        var t=smoothstep(0.,1.,(frame-765.)/128.)
        camera.fov=43.
        view(Vector3(-47.,21.,-17.).lerp(Vector3(-55.,18.,-22.),t),Vector3(-418.,94.,-2.))
        if frame==854: frame_grab("planetarium")
    if frame==900:
        var distance=city.location("1").distance_to(Vector2(0,.68))
        print("STREET WALK ",city.location("1")," metres from order ",distance)
        city.silence()
        quit(0 if distance<2. else 2)
    return false
