extends SceneTree
## Render each shipping tier from the same eye, with the actual scene materials.
## Run against an office_stage.py project with -- --out=/absolute/existing/directory.
var game
var booth = SubViewport.new()
var eye = Camera3D.new()
var subjects = []
var live = {}
var output = ""
var errors = 0

func _initialize():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--out="): output=arg.trim_prefix("--out=")
    if not DirAccess.dir_exists_absolute(output):
        push_error("Choose an existing capture directory with --out=")
        quit(1)
        return
    game=load("res://records/office.tscn").instantiate()
    game.reviewing=true
    root.add_child(game)
    capture.call_deferred()

func paired_kit(file,parts,distance):
    var kit=load("res://records/"+file+".glb").instantiate()
    for group in parts:
        var tiers=[[],[]]
        for part in group:
            for tier in 2:
                var suffix="Near" if tier==0 else "Far"
                if tier==1 and not kit.has_node(part+suffix): suffix="Play"
                var mesh=kit.get_node(part+suffix).mesh
                if live.has(mesh): tiers[tier].append(live[mesh])
                else:
                    push_error("Missing live mesh "+file+"/"+part+suffix)
                    errors+=1
        if tiers[0].size()==group.size() and tiers[1].size()==group.size():
            subjects.append([file+"-"+group[0],tiers,distance])
    kit.free()

func collect():
    for node in game.find_children("*","MeshInstance3D",true,false):
        if node.mesh and not live.has(node.mesh): live[node.mesh]=node
    paired_kit("street_machines",[["Newsstand"],["Sunpop"],["Atlas"]],21.)
    paired_kit("meridian_tickets",[["Booking"]],33.)
    paired_kit("civic_shopfit",[["Records"],["Dispatch"]],33.)
    paired_kit("entrance_fittings",[["Records"],["Dispatch"],["Clock"],["Exchange"],["Zephyr"]],30.)
    paired_kit("atom_fountain",[["Body"]],10.)
    paired_kit("lyric_marquee",[["Marquee","Palace","FoyerGlass","CanopyLeaves"]],54.)
    paired_kit("lyric_marquee",[["Rehearsal","StudioGlass"]],57.)
    var traffic=game.world.traffic
    for kind in traffic.TYPES+["Tram"]:
        var tiers=[[],[]]
        for tier in 2:
            var node=MeshInstance3D.new()
            node.mesh=traffic.assets[kind+("Near" if tier==0 else "Far")]
            node.set_meta("livery",1)
            traffic.dress(node,false)
            node.visible=false
            game.add_child(node)
            tiers[tier].append(node)
        subjects.append(["fleet-"+kind,tiers,68. if kind=="Tram" else 50.])
    var roles={}
    for bot in game.runner.bots:
        if bot.lods.is_empty(): continue
        var name=bot.lods[0].mesh.resource_path.get_file().split(".")[0]
        if roles.has(name):continue
        roles[name]=true
        subjects.append([name,[[bot.lods[0]],[bot.lods[1]]],23.5])
    # Lead coach with nose and doors. Keep the door pose fixed across both swaps.
    var train=game.world.rail.trains[0]
    for tier in 2:
        for leaf in 2: train.doors[tier][leaf].position=Vector3(-1.54,0.,(2*leaf-1)*.4)
    train.glass.set_shader_parameter("door_travel",0.)
    for tier in 2:
        var sets=[train.groups[tier][0].get_children(),train.groups[tier+1][0].get_children()]
        var projected_height=57. if tier==0 else 16.
        var d=720.*3.75/(2.*projected_height*tan(deg_to_rad(game.camera.fov)*.5))
        subjects.append(["skytrain-"+str(tier),sets,d])

func copy_body(source):
    var copy=MeshInstance3D.new()
    copy.mesh=source.mesh
    copy.material_override=source.material_override
    for i in copy.mesh.get_surface_count():
        copy.set_surface_override_material(i,source.get_surface_override_material(i))
    copy.lod_bias=source.lod_bias
    copy.cast_shadow=source.cast_shadow
    copy.transform=source.global_transform
    booth.add_child(copy)
    return copy

func capture():
    await process_frame
    game.set_process(false)
    game.silence()
    game.ui.root.hide()
    root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    booth.size=Vector2i(640,480)
    booth.world_3d=World3D.new()
    booth.transparent_bg=true
    booth.msaa_3d=root.msaa_3d
    root.add_child(booth)
    var env=game.find_children("*","WorldEnvironment",true,false)[0].environment.duplicate()
    # Keep the Harbour sky for IBL. Alpha makes silhouette and surface comparisons independent of it.
    env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color.BLACK
    booth.world_3d.environment=env
    var sun=game.find_children("*","DirectionalLight3D",true,false)[0]
    var key=sun.duplicate()
    booth.add_child(key)
    key.global_transform=sun.global_transform
    booth.add_child(eye)
    eye.near=.08
    eye.far=2000.
    eye.fov=rad_to_deg(2.*atan(tan(deg_to_rad(game.camera.fov)*.5)*booth.size.y/720.))
    collect()
    for subject in subjects:
        var tiers=[[],[]]
        var box:AABB
        for tier in 2:
            for src in subject[1][tier]:
                var body=copy_body(src)
                tiers[tier].append(body)
                var bounds=body.transform*body.mesh.get_aabb()
                box=bounds if box.size==Vector3.ZERO else box.merge(bounds)
        var target=box.get_center()
        var basis=subject[1][0][0].global_basis.orthonormalized()
        var distance=subject[2]
        for index in 3:
            var local=[Vector3(.22,.42,1.),Vector3(1.,.42,.35),Vector3(-.42,.32,-1.)][index]
            eye.look_at_from_position(target+basis*local.normalized()*distance,target,Vector3.UP)
            for tier in 2:
                for n in 2:
                    for body in tiers[n]: body.visible=n==tier
                booth.render_target_update_mode=SubViewport.UPDATE_ONCE
                await RenderingServer.frame_post_draw
                var image=booth.get_texture().get_image()
                if image.save_png("%s/%s-%s-%s.png"%[output,subject[0],index,tier])!=OK:errors+=1
                await process_frame
        for group in tiers:
            for body in group:body.free()
    print("LOD_REVIEW subjects=",subjects.size()," errors=",errors)
    quit(int(errors>0))
