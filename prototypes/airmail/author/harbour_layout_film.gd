extends SceneTree
# Fixed cameras for reviewing the source massing at the same lens and scale in Godot.
# -- --office-review <existing frames directory> [--stills]
var game
var camera=Camera3D.new()
var frame=0
var shots=[]
var output=""
var stills=false

func _initialize():
    var args=OS.get_cmdline_user_args()
    stills="--stills" in args
    output=args[args.find("--office-review")+1]
    game=load("res://records/office.tscn").instantiate()
    root.add_child(game)
    root.add_child(camera)
    camera.near=game.L.HARBOUR.data.lens.near
    camera.far=game.L.HARBOUR.data.lens.far
    var focus=game.L.HARBOUR.data.focus
    shots=[
        ["cafe",focus,70.,31.,16.7],["opening",focus,19.,22.05,16.5],
        ["records",[-14.,4.,3.],-32.,25.,45.],
        ["street-plan",[-37.,0.,-7.],0.,90.,152.],
        ["rail-plan",[-23.5,0.,-8.],0.,90.,204.],
    ]
    for v in game.L.HARBOUR.data.outlooks.slice(1):
        var c=v.camera
        shots.append([v.name.to_snake_case().replace(" ","-"),c.focus,c.yaw,c.pitch,c.distance,c.get("bias",5.)])
    shots.append(["home",focus,69.,30.,21.])

func frame_camera(shot,p):
    var a=shot[1]
    var focus=Vector3(a[0],a[1],a[2])
    if shot[3]>=89.:
        camera.projection=Camera3D.PROJECTION_ORTHOGONAL
        camera.size=shot[4]*root.size.y/root.size.x
        camera.position=focus+Vector3.UP*390.
        camera.rotation=Vector3(-PI*.5,0.,0.)
    else:
        camera.projection=Camera3D.PROJECTION_PERSPECTIVE
        camera.fov=game.L.HARBOUR.data.lens.fov
        var yaw=deg_to_rad(shot[2]+p*5.)
        var pitch=deg_to_rad(shot[3])
        var d=shot[4]*(1.-.025*p)
        camera.position=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*d
        var tilt=pitch-deg_to_rad(minf(shot[5] if shot.size()>5 else 18.,shot[3]*.82))
        camera.rotation=Vector3(-tilt,yaw,0.)
    camera.current=true

func _process(_dt):
    frame+=1
    var hold=4 if stills else 78
    var index=(frame-1)/hold
    if index>=shots.size():
        game.leave_office()
        return false
    var shot=shots[index]
    game.ui.root.hide()
    frame_camera(shot,0. if stills else sin(((frame-1)%hold/float(hold)-.5)*PI))
    if (frame-1)%hold==int(hold/2.): capture(shot[0])
    return false

func capture(title):
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(output+"/"+title+".png")
