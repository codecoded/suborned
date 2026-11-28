extends SceneTree
# One set of player camera positions and fixed sim steps for both release packs.
class Film:
    extends Node
    var city
    var frame = 0
    var images = {42:"Post apron", 157:"Sorting hall roof", 247:"Cast stone and metal", 341:"Press lane", 462:"Through the court", 555:"Delivery windows"}
    func save_still(title):
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg(city.run_options.proof.path_join(title+".jpg"),.95)
    func pose(p, yaw, overhead, zoom):
        var real_position = city.guide.position
        var real_pan = city.plan_marks.pan
        city.guide.position = Vector3(p.x, .165, p.y)
        city.plan_marks.pan = Vector3.ZERO
        city.iso = overhead
        city.yaw = yaw
        city.zoom = zoom
        city.update_camera()
        city.guide.position = real_position
        city.plan_marks.pan = real_pan
    func _process(_delta):
        if frame == 1:
            city.hud.hide()
        if frame == 75 or frame == 295 or frame == 480:
            city.cell.select_member(-1)
            var target = Vector2(-6., -14.2) if frame == 75 else (Vector2(2.,-13.8) if frame == 295 else Vector2(8.2,-19.6))
            city.cell.issue(target)
        if frame < 118:
            var t = smoothstep(0.,117.,frame)
            pose(Vector2(-10.,-15.).lerp(Vector2(-11.8,-15.7),t),lerpf(-1.31,-1.08,t),true,lerpf(13.,13.8,t))
        elif frame < 219:
            var t = smoothstep(118.,218.,frame)
            pose(Vector2(-19.6,-8.7).lerp(Vector2(-16.75,-10.35),t),lerpf(-1.64,-1.28,t),true,lerpf(20.,17.,t))
        elif frame < 301:
            var t = smoothstep(219.,300.,frame)
            city.iso = false
            city.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
            city.camera.fov = 53.
            city.camera.position = Vector3(-16.65, 3.05, -11.85).lerp(Vector3(-15.8, 2.62, -12.7),t)
            city.camera.look_at(Vector3(-12.3, .17, -15.85))
        elif frame < 410:
            var t = smoothstep(301.,409.,frame)
            pose(Vector2(-10.5,-14.65).lerp(Vector2(3.5,-13.9),t),lerpf(-1.21,-.97,t),true,lerpf(12.,16.7,t))
        elif frame < 510:
            var t = smoothstep(410.,509.,frame)
            pose(Vector2(-9.,-14.8).lerp(Vector2(-4.,-13.9),t),lerpf(-1.52,-1.34,t),false,13.)
        else:
            var t = smoothstep(510.,619.,frame)
            pose(Vector2(4.,-16.).lerp(Vector2(8.8,-19.),t),lerpf(-1.12,-.73,t),true,lerpf(16.,17.5,t))
        if images.has(frame) and not str(city.run_options.get("proof","")).is_empty():
            save_still(images[frame])
        if frame==620:
            city.leave_block()
        frame+=1
func _initialize():call_deferred("start")
func start():
    var city=load("res://street.tscn").instantiate()
    root.add_child(city)
    var film=Film.new()
    film.city=city
    film.process_priority=50
    root.add_child(film)
