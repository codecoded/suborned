# Capture the live route with --fixed-fps 60 --script <this file> -- --office-review --art=<dir> --shot=0..3.
extends SceneTree

const FPS=60
const BOTS=[9,8,11,14]
const STARTS=[11.75,5.85,5.55,8.4]
const DURATIONS=[8.,6.30,6.20,6.]
# The dolly follows the interpolated chassis after the game advances. Keep the
# heading fixed so both the rolling contact and the change of course are visible.
const OFFSETS=[Vector3(2.18,1.05,3.30),Vector3(2.48,1.21,2.20),Vector3(-1.55,.88,2.45),Vector3(2.10,1.06,2.65)]
const HEIGHT=[.72,.86,.39,.72]
var game
var out=""
var shot=0
var still=false
var frame=0
var started=false
var dolly=Vector3.ZERO

func _initialize():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--art="):out=arg.trim_prefix("--art=")
        if arg.begins_with("--shot="):shot=int(arg.trim_prefix("--shot="))
        if arg=="--stills":still=true
    if out.is_empty() or shot<0 or shot>=BOTS.size():
        push_error("Supply --art=<frame directory> and --shot=0..3")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    game=load("res://records/office.tscn").instantiate()
    game.reviewing=true
    root.add_child(game)

func advance_game(dt):
    game.advance(dt)
    game.people.update_crowd(dt,game.mission.clock)
    game.world.street_time(game.mission.clock)

func prepare(bot):
    game.set_process(false)
    game.silence()
    game.ui.root.hide()
    for marker in [game.ring,game.destination,game.hover,game.docket]+game.contact_tags.values():marker.hide()
    for agent in game.profiles.bodies:
        for part in agent:part.material_overlay=null
    game.nav.rooms.draw_for("")
    game.world.reading_room.hide()
    game.camera.fov=35.
    game.camera.near=.08
    game.camera.position=game.people.place(bot.at)+OFFSETS[shot]
    for tick in roundi(STARTS[shot]*FPS):advance_game(1./FPS)
    dolly=bot.body.global_position
    started=true

func _process(_dt):
    if not game.is_node_ready():return false
    var bot=game.runner.bots[BOTS[shot]]
    if not started:prepare(bot)
    var count=roundi(DURATIONS[shot]*FPS)
    if frame>=count:quit();return false
    advance_game(1./FPS)
    var p=bot.body.global_position
    dolly=dolly.lerp(p,1.-exp(-5.8/FPS))
    game.camera.look_at_from_position(dolly+OFFSETS[shot],dolly+Vector3.UP*HEIGHT[shot],Vector3.UP)
    if not still or frame%90==0:record(frame)
    frame+=1
    return false

func record(index):
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_jpg(out+"/%04d.jpg"%index,.94)
