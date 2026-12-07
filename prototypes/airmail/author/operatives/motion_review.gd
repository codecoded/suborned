extends Control
## Offline camera stage using the four shipping Godot scenes and their imported AnimationPlayers.
const MODELS=[preload("res://assets/scout.glb"),preload("res://assets/fixer.glb"),preload("res://assets/tech.glb"),preload("res://assets/enforcer.glb")]
const ROLES=["Scout","Fixer","Tech","Enforcer"]
const GAITS=preload("res://records/cell_gaits.json")
const SPECIAL=["receiver","persuade","work_panel","take_charge"]
const SHOTS=["Walk","Run","Climb stairs","Descend stairs","Open Dispatch","Role actions","Draw and fire"]
const LENGTH=[3.,3.,2.7,2.7,2.2,2.4,2.7]
var views=[]
var receiver
var caption=Label.new()
var mats={}

func paint(hex):
    if mats.has(hex): return mats[hex]
    var m=StandardMaterial3D.new()
    m.albedo_color=Color(hex)
    m.roughness=.79
    mats[hex]=m
    return m

func box(parent,at,dimensions,shade):
    var obj=MeshInstance3D.new()
    var mesh=BoxMesh.new()
    mesh.size=dimensions
    mesh.material=paint(shade)
    obj.mesh=mesh
    obj.position=at
    parent.add_child(obj)
    return obj

func panel(index):
    var container=SubViewportContainer.new()
    container.stretch=true
    add_child(container)
    var viewport=SubViewport.new()
    viewport.own_world_3d=true
    viewport.msaa_3d=Viewport.MSAA_2X
    container.add_child(viewport)
    var root3=Node3D.new()
    viewport.add_child(root3)
    var world=WorldEnvironment.new()
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#26343d")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#f4ede2")
    env.ambient_light_energy=.43
    world.environment=env
    root3.add_child(world)
    var sun=DirectionalLight3D.new()
    sun.rotation_degrees=Vector3(-48,25,0)
    sun.light_energy=.94
    sun.light_color=Color("#fff0cf")
    sun.shadow_enabled=true
    root3.add_child(sun)
    var rim=DirectionalLight3D.new()
    rim.rotation_degrees=Vector3(-16,200,0)
    rim.light_color=Color("#b3d6ff")
    rim.light_energy=.32
    root3.add_child(rim)
    var camera=Camera3D.new()
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.size=2.05
    root3.add_child(camera)
    camera.position=Vector3(3.9,2.05,2.85)
    camera.look_at(Vector3(0,.91,0))
    var op=MODELS[index].instantiate()
    root3.add_child(op)
    var anim=op.find_child("AnimationPlayer",true,false)
    anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    var receiver_prop=null
    if index==0:
        receiver_prop=preload("res://records/scout_receiver.gd").new()
        receiver_prop.attach(op)
    var gear=op.find_children("CellWeapon*","MeshInstance3D",true,false)
    var flats=Node3D.new()
    var stairs=Node3D.new()
    root3.add_child(flats)
    root3.add_child(stairs)
    for i in range(-15,16):
        box(flats,Vector3(0,-.055,float(i)*.80),Vector3(14,.105,.796),"#565857" if i%2==0 else "#605f5a")
        box(stairs,Vector3(0,-.42+GAITS.data.stairs.riser*i,GAITS.data.stairs.tread*i),Vector3(9,.84,GAITS.data.stairs.tread),"#847765" if i%2==0 else "#897d6b")
    var leaf=Node3D.new()
    root3.add_child(leaf)
    box(leaf,Vector3(0,.96,0),Vector3(1.38,1.92,.055),"#353a3a")
    box(leaf,Vector3(0,1.31,-.036),Vector3(1.25,.91,.016),"#638489")
    box(leaf,Vector3(0,.63,-.036),Vector3(1.25,.39,.016),"#476966")
    box(leaf,Vector3(-.12,1.0,-.055),Vector3(.16,.24,.028),"#b39459")
    var label=Label.new()
    label.text=ROLES[index]
    label.mouse_filter=Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size",21)
    label.add_theme_color_override("font_color",Color("#ffeed3"))
    label.add_theme_constant_override("outline_size",5)
    add_child(label)
    views.append({"receiver":receiver_prop,"panel":container,"label":label,"player":anim,"rig":op,"flat":flats,"steps":stairs,"leaf":leaf,"gear":gear,"camera":camera})

func layout():
    var size2=get_viewport_rect().size
    var cell=Vector2(size2.x*.5,(size2.y-44.)*.5)
    for i in views.size():
        var pos=Vector2((i%2)*cell.x,44.+floori(i/2.)*cell.y)
        views[i].panel.position=pos
        views[i].panel.size=cell-Vector2.ONE
        views[i].label.position=pos+Vector2(12,7)
    caption.position=Vector2(14,5)

func _ready():
    for i in 4: panel(i)
    caption.add_theme_font_size_override("font_size",23)
    add_child(caption)
    layout()
    resized.connect(layout)
    show_time(0.)
    if OS.has_feature("web"):
        receiver=JavaScriptBridge.create_callback(receive_time)
        JavaScriptBridge.get_interface("window").showMotionFrame=receiver

func receive_time(args):
    show_time(float(args[0]))

func show_time(time):
    var shot=0
    while shot<LENGTH.size()-1 and time>=LENGTH[shot]:
        time-=LENGTH[shot]
        shot+=1
    caption.text="The Handover   /   "+SHOTS[shot]
    for i in 4:
        var v=views[i]
        var verb=["stride_walk","run","step_up","step_down","open_door",SPECIAL[i],"fire"][shot]
        var local=time
        if shot==4: local=clampf(time-.25,0.,.84)
        if shot==6:
            if time<.62:
                verb="draw"
                local=time
            elif time<1.04 or fmod(time-1.04,.70)>.32:
                verb="aim"
            else: local=fmod(time-1.04,.70)
        var player:AnimationPlayer=v.player
        if player.current_animation!=verb: player.play(verb,0.)
        var dur=player.get_animation(verb).length
        var loop=shot<4 or (shot==5 and i in [0,2])
        player.seek(fposmod(local,dur) if loop else minf(local,dur-.001),true)
        player.advance(0.)
        if v.receiver: v.receiver.held(verb=="receiver")
        for part in v.gear: part.visible=shot==6
        v.steps.visible=shot in [2,3]
        v.flat.visible=not v.steps.visible
        v.leaf.visible=shot==4
        v.leaf.position=Vector3(-1.55*smoothstep(.58,1.0,time),0,.53)
        var gait=GAITS.data.operatives[i]
        var step_depth=GAITS.data.stairs.tread
        var riser=GAITS.data.stairs.riser
        var speed=[gait.get("walk_speed",GAITS.data.walk_speed),gait.run_speed,2.*step_depth/gait.step_up,-2.*step_depth/gait.step_down,0.,0.,0.][shot]
        v.flat.position.z=-fposmod(speed*time,1.6)
        var dist=fposmod(speed*time,2.*step_depth)
        v.steps.position=Vector3(0,(.5-dist/step_depth)*riser,.5*step_depth-dist)
        v.rig.rotation.y=PI if shot==3 else 0.
        var angle=Vector3(3.9,2.05,-1.95) if shot==4 else Vector3(3.9,2.05,2.85)
        v.camera.position=angle
        v.camera.look_at(Vector3(0,.91,0))
