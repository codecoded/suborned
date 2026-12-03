extends SceneTree
## Bake the saloon and driving cab from the street-detail coach, with the glass removed.
## Run against the staged Handover project with -- --out=/absolute/path/skytrain_cabin.png.
var game
var booth=SubViewport.new()
var eye=Camera3D.new()
var output=""
func _initialize():
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): output=a.trim_prefix("--out=")
    if output.is_empty():quit(1);return
    game=load("res://records/office.tscn").instantiate()
    game.reviewing=true
    root.add_child(game)
    bake.call_deferred()

func bake():
    await process_frame
    game.set_process(false)
    game.silence()
    booth.world_3d=World3D.new()
    booth.msaa_3d=Viewport.MSAA_4X
    booth.transparent_bg=true
    root.add_child(booth)
    var env=game.find_children("*","WorldEnvironment",true,false)[0].environment.duplicate()
    env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    env.background_mode=Environment.BG_COLOR
    env.fog_enabled=false
    booth.world_3d.environment=env
    var sun=game.find_children("*","DirectionalLight3D",true,false)[0].duplicate()
    booth.add_child(sun)
    var train=game.world.rail.trains[0]
    for leaf in 2:train.doors[0][leaf].position=Vector3(-1.54,0.,(2*leaf-1)*.4)
    for n in train.groups[0][0].get_children():
        if n.name in [&"windows",&"windshield"]:continue
        var mesh=MeshInstance3D.new()
        mesh.mesh=n.mesh
        mesh.material_override=n.material_override
        mesh.transform=n.transform
        booth.add_child(mesh)
    booth.add_child(eye)
    eye.projection=Camera3D.PROJECTION_ORTHOGONAL
    eye.size=2.16
    var atlas=Image.create_empty(512,256,false,Image.FORMAT_RGBA8)
    atlas.fill(Color.TRANSPARENT)
    for i in 3:
        var size=Vector2i(144 if i==2 else 320,96)
        var target=Vector3(0,1.6,0)
        var dir=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK][i]
        var offset=[Vector2i(4,4),Vector2i(4,108),Vector2i(336,4)][i]
        booth.size=size
        eye.look_at_from_position(target+dir*12.,target,Vector3.UP)
        booth.render_target_update_mode=SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        var shot=booth.get_texture().get_image()
        shot.convert(Image.FORMAT_RGBA8)
        atlas.blit_rect(shot,Rect2i(Vector2i.ZERO,size),offset)
        # Extrude the capture edges through four gutter texels for the lower mips.
        for j in range(1,5):
            atlas.blit_rect(shot,Rect2i(0,0,size.x,1),offset-Vector2i(0,j))
            atlas.blit_rect(shot,Rect2i(0,size.y-1,size.x,1),offset+Vector2i(0,size.y-1+j))
            atlas.blit_rect(shot,Rect2i(0,0,1,size.y),offset-Vector2i(j,0))
            atlas.blit_rect(shot,Rect2i(size.x-1,0,1,size.y),offset+Vector2i(size.x-1+j,0))
        await process_frame
    quit(int(atlas.save_png(output)!=OK))
