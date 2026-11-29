extends SceneTree

# Native captures of the playable world. The film sends ordinary squad orders and rides the lifts.
var city
var lens=Camera3D.new()
var folder=""
var mode="stills"
var frame=0
var beat=0
var elapsed=0.
var shots=[]
var travel_time=0.

func _initialize():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("out="): folder=arg.trim_prefix("out=")
        if arg=="film":mode="film"
    city=load("res://records/office.tscn").instantiate()
    root.add_child(city)
    root.size=Vector2i(1280,720)
    root.add_child(lens)
    lens.far=1400.
    shots=[
        ["stud-crossing",Vector3(-34.1,2.51,-7.65),Vector3(-22.0,1.21,-19.8),58.],
        ["quay-shuttle",Vector3(-82,3.,14.7),Vector3(-69.2,1.62,9.45),55.],
        ["traction-at-platform",Vector3(-69.55,1.25,19.18),Vector3(-70.5,.85,9.45),59.],
        ["ticket-arcade",Vector3(-43.6,2.23,3.07),Vector3(-50.8,1.50,-4.33),62.],
        ["street-gallery",Vector3(-65.5,2.50,-20.8),Vector3(-41.6,5.56,-26.6),61.],
        ["exchange-gallery",Vector3(-65.0,12.13,-18.94),Vector3(-43.2,10.34,-24.4),57.],
        ["quay-concourse",Vector3(-46.4,27.51,5.26),Vector3(-39.7,24.71,-17.8),58.],
        ["block-plan",Vector3(-46,124,-15),Vector3(-46,0,-15),86.],
        ["court-plan",Vector3(-48,112,-13),Vector3(-48,0,-13),49.],
        ["junction-plan",Vector3(-28,77,-11),Vector3(-28,0,-11),25.],
        ["opening-30",null,null,30.],["opening-49",null,null,49.],["opening-77",null,null,77.]]
func draw_all():
    for item in city.world.occluders:item[0].show()
    city.world.office_shell.show()
    city.nav.rooms.dispatch_shell.show()
    city.nav.rooms.cafe_shell.show()
    city.nav.rooms.cafe_roof.show()

func pose(at,aim):
    lens.current=true
    lens.position=at
    lens.look_at(aim,Vector3.FORWARD if absf(at.x-aim.x)+absf(at.z-aim.z)<.001 else Vector3.UP)

func still(i):
    var shot=shots[i]
    if shot[1]==null:
        city.ui.root.show()
        city.camera.current=true
        city.yaw=deg_to_rad(shot[3])
        city.camera_at(1.)
    else:
        city.ui.root.hide()
        var top=String(shot[0]).ends_with("plan")
        lens.projection=Camera3D.PROJECTION_ORTHOGONAL if top else Camera3D.PROJECTION_PERSPECTIVE
        if top:lens.size=shot[3]
        else:lens.fov=shot[3]
        pose(shot[1],shot[2])
        draw_all()

func save_shot(name):
    if folder=="": return
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_jpg(folder+"/"+name+".jpg",.91)

func _process(dt):
    if not city.is_node_ready():return false
    frame+=1
    if mode=="stills":
        city.set_process(false)
        city.advance(1./30.)
        city.people.update_crowd(1./30.,city.mission.clock)
        city.world.street_time(city.mission.clock)
        for tag in city.contact_tags.values(): tag.hide()
        city.hover.hide()
        var i=floori((frame-1)/5.)
        if i>=shots.size(): city.leave_office();return false
        still(i)
        if frame%5==4:save_shot(shots[i][0])
        return false
    if beat>7:return false
    elapsed+=dt
    travel_time+=dt
    if frame>2400:
        print("ROAD FILM stalled ",beat," ",city.people.trips," ",city.people.aims)
        quit(1)
        return false
    match beat:
        0:
            lens.fov=57.
            city.ui.root.hide()
            draw_all()
            pose(Vector3(-83.+elapsed*.52,3.09,15.7),Vector3(-69.4,1.8,9.15))
            if elapsed<3.5:return false
            city.ui.root.show()
            city.camera.current=true
            city.select(-1,false)
            city.yaw=deg_to_rad(31.)
            city.dist=24.
            city.move_to(Vector2(-58.,-23.2),1,0)
        1:
            if city.people.layers["1"]!=1:return false
            save_shot("squad-on-gallery")
        2:
            if not city.people.aims.is_empty():return false
            city.yaw=deg_to_rad(60.)
            city.move_to(Vector2(-39.7,-3.4),2,1)
        3:
            if city.people.layers["1"]!=2:return false
            save_shot("squad-on-concourse")
        4:
            if not city.people.aims.is_empty():return false
            city.select(1,false)
            city.move_to(Vector2(-53.2,1.8),0,3)
        5:
            if not city.people.on_ground("1") or city.people.trips.has("1"):return false
        6:
            if city.people.aims.has("1") or elapsed<1.:return false
            save_shot("squad-at-quay")
        7:
            if elapsed<1.3:return false
            print("ROAD FILM completed physical round trip, ",frame," frames")
            city.leave_office()
    elapsed=0
    beat+=1
    return false
