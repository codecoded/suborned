extends SceneTree

# Read the saved fleet export and its actual game materials. Frame both LODs from the same platform position.
var frame=0
var host=Node3D.new()
var camera=Camera3D.new()
var fleet
var out=""
var shots=[
    ["running-gear-near",Vector3(-8.1,2.2,8.7),Vector3(0,1.23,0),"TramNear"],
    ["running-gear-far",Vector3(-8.1,2.2,8.7),Vector3(0,1.23,0),"TramFar"],
    ["side-elevation",Vector3(-13.4,1.22,.30),Vector3(0,1.22,0),"TramNear"],
    ["guide-shoes",Vector3(-6.2,-2.1,5.8),Vector3(0,.52,1.1),"TramNear"]]

func _initialize():call_deferred("build")

func rail(x):
    var n=MeshInstance3D.new()
    var box=BoxMesh.new()
    box.size=Vector3(.075,.045,18.)
    n.mesh=box
    var m=StandardMaterial3D.new()
    m.albedo_color=Color("#a4aba9")
    m.roughness=.34
    m.metallic=.58
    n.material_override=m
    host.add_child(n)
    n.position=Vector3(x,-.021,0)

func build():
    out=OS.get_cmdline_user_args()[-1]
    root.size=Vector2i(1280,720)
    root.add_child(host)
    var sky=WorldEnvironment.new()
    sky.environment=Environment.new()
    sky.environment.background_mode=Environment.BG_COLOR
    sky.environment.background_color=Color("#354b4d")
    sky.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    sky.environment.ambient_light_color=Color("#d5d8cb")
    sky.environment.ambient_light_energy=.53
    host.add_child(sky)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-44,-57,0)
    sun.light_color=Color("#ffefdb")
    sun.light_energy=.81
    host.add_child(sun)
    var fill=DirectionalLight3D.new()
    fill.rotation_degrees=Vector3(-25,120,0)
    fill.light_color=Color("#c1d9df")
    fill.light_energy=.34
    host.add_child(fill)
    host.add_child(camera)
    camera.current=true
    camera.fov=43.
    fleet=load("res://roadkit/traffic.gd").new()
    fleet.setup(host,{"routes":[],"tram":{"z":0.,"stops":[-1.,0.,1.]}},[])
    fleet.tram.transform=Transform3D.IDENTITY
    rail(-.7175)
    rail(.7175)

func _process(_dt):
    if fleet==null:return false
    var i=floori(frame/5.)
    if i>=shots.size():
        quit()
        return false
    var shot=shots[i]
    fleet.tram.mesh=fleet.assets[shot[3]]
    fleet.dress(fleet.tram,false)
    camera.look_at_from_position(shot[1],shot[2])
    if frame%5==3: capture(shot[0])
    frame+=1
    return false

func capture(title):
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_jpg(out+"/"+title+".jpg",.92)
