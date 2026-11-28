extends SceneTree

# Each zoom keeps north, the centre of the frame and the simulation tick fixed.
# Sizes are the visible north–south span in metres, within the squad camera's range.
const CENTRES = {
    "Parcel Court": Vector2(-.7, -16.9),
    "Post forecourt": Vector2(-12.9, -17.55),
    "Receiving lane": Vector2(8.4, -17.35),
    "Tram booking windows": Vector2(4.4, 3.)
}
const SPANS = [34, 18, 10]


func _initialize():
    call_deferred("survey")


func survey():
    var folder = ""
    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("proof="):
            folder = argument.trim_prefix("proof=")
    if folder.is_empty() or "memory=1" not in OS.get_cmdline_user_args():
        push_error("Supply -- memory=1 proof=/path/to/screenshots")
        quit(1)
        return
    if DirAccess.make_dir_recursive_absolute(folder) != OK:
        push_error("Cannot create the capture directory.")
        quit(1)
        return
    root.content_scale_size = Vector2i(1920,1080)
    root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
    var city = load("res://street.tscn").instantiate()
    root.add_child(city)
    for frame in 18:
        await process_frame
    city.hud.hide()
    city.iso = true
    city.update_camera()
    city.plan_marks.hide()
    for tag in city.dialogue.tags:
        tag.hide()
    city.process_mode = Node.PROCESS_MODE_DISABLED
    city.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    for place in CENTRES:
        var centre: Vector2 = CENTRES[place]
        # Looking straight down with north at the top avoids a singular UP vector.
        city.camera.position = Vector3(centre.x, 29., centre.y)
        city.camera.look_at(Vector3(centre.x, 0., centre.y), Vector3.FORWARD)
        for span in SPANS:
            city.camera.size = span
            for frame in 6:
                await RenderingServer.frame_post_draw
            var pixels = root.get_texture().get_image()
            var filename = "%s - %d m.png" % [place, span]
            if pixels.get_size() != Vector2i(1920, 1080) or pixels.save_png(folder.path_join(filename)) != OK:
                push_error("Could not save a full-resolution capture of " + filename)
                quit(1)
                return
            print(filename, " ", pixels.get_size(), " centre ", centre)
    city.process_mode = Node.PROCESS_MODE_INHERIT
    city.leave_block()
