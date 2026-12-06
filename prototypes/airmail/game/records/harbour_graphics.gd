extends RefCounted

# Compatibility compiles a material's lighting and shadow variants on its first
# real draw. Exercise the opening street, near LODs and outer districts while the
# Web loader still covers the canvas. Use the player's viewport and shadow setup.
const DISTRICTS = ["Fountain Court", "Lyric Cinema", "Tramworks Lane", "Sunset Lido",
    "Crown Circus", "Radiogram House", "Zephyr Hall", "Harbour Roofs"]
# The opening has priority. Only spend the time left in this budget on other
# headings and neighbourhoods. They also prepare naturally during exploration.
const OPTIONAL_VIEW_BUDGET_MS = 3500

static func prepare_opening(game):
    # Each new WebGL material can synchronously link several driver programs.
    # Give Chrome a frame between small groups. Preserve the geometry's actual
    # visibility (including cutaways and LODs) and all its camera-layer bits.
    var geometry: Array[GeometryInstance3D] = []
    var masks := PackedInt32Array()
    for node in game.find_children("*", "GeometryInstance3D", true, false):
        if node.is_visible_in_tree() and node.layers != 0:
            geometry.append(node)
            masks.append(node.layers)
            node.layers = 0
    await RenderingServer.frame_post_draw
    var first := 0
    var count := 6
    var last_percent := -1
    var drone = game.ui.drone
    while first < geometry.size():
        var start := Time.get_ticks_msec()
        var end := mini(first + count, geometry.size())
        for i in range(first, end):
            if is_instance_valid(geometry[i]):
                geometry[i].layers = masks[i]
        if drone.flying:
            drone.optics.render_target_update_mode = SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        var spent := Time.get_ticks_msec() - start
        if spent > 90: count = maxi(1, count >> 1)
        elif spent < 35: count = mini(48, count + 4)
        first = end
        var percent := roundi(100. * first / geometry.size())
        if percent != last_percent:
            JavaScriptBridge.eval("window.dispatchEvent(new CustomEvent('harbour-graphics-progress',{detail:%d}))" % percent, true)
            last_percent = percent

static func prepare(game):
    var window: Window = game.get_window()
    if window.has_meta(&"harbour_graphics_ready"):
        game.fire.effects.bursts.warm(game)
        return
    JavaScriptBridge.eval("performance.mark('harbour-graphics-start'); window.dispatchEvent(new Event('harbour-graphics-start'))", true)
    var deadline := Time.get_ticks_msec() + OPTIONAL_VIEW_BUDGET_MS
    var camera: Camera3D = game.camera
    var opening := camera.transform
    var mode: int = game.process_mode
    game.process_mode = Node.PROCESS_MODE_DISABLED
    await prepare_opening(game)
    # Exercise the local light and particles after the street's base materials
    # are ready, so this frame only pays for the additional lighting variants.
    game.fire.effects.bursts.warm(game)
    var focus := Vector3(game.focus.x, game.camera_height + 1.12, game.focus.y)
    var offset := opening.origin - focus
    for step in 4:
        if step > 0 and Time.get_ticks_msec() >= deadline: break
        var rotation := Basis(Vector3.UP, step * PI * .5)
        camera.transform = Transform3D(rotation * opening.basis, focus + rotation * offset)
        game.profiles.update(game)
        await RenderingServer.frame_post_draw
        if step == 0:
            JavaScriptBridge.eval("performance.mark('harbour-opening-drawn')", true)
    for outlook in game.L.HARBOUR.data.outlooks:
        if Time.get_ticks_msec() >= deadline: break
        if outlook.name not in DISTRICTS: continue
        var view: Dictionary = outlook.camera
        var aim := Vector3(view.focus[0], view.focus[1], view.focus[2])
        var pitch := deg_to_rad(float(view.pitch))
        var yaw := deg_to_rad(float(view.yaw))
        var direction := Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch))
        camera.look_at_from_position(aim + direction * float(view.distance), aim)
        game.profiles.update(game)
        await RenderingServer.frame_post_draw
    camera.transform = opening
    game.profiles.update(game)
    await RenderingServer.frame_post_draw
    game.process_mode = mode
    window.set_meta(&"harbour_graphics_ready", true)
    JavaScriptBridge.eval("performance.measure('harbour-prepare-graphics','harbour-graphics-start')", true)
    notify_ready()

static func notify_ready():
    JavaScriptBridge.eval("window.dispatchEvent(new Event('harbour-graphics-ready'))", true)
