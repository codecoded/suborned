extends RefCounted

# Compatibility compiles a material's lighting and shadow variants on its first
# real draw. Exercise the opening street, near LODs and outer districts while the
# Web loader still covers the canvas. Use the player's viewport and shadow setup.
const DISTRICTS = ["Fountain Court", "Lyric Cinema", "Tramworks Lane", "Sunset Lido",
    "Crown Circus", "Radiogram House", "Zephyr Hall", "Harbour Roofs"]
# A slow driver can spend seconds on one view. Finish that draw, then let the
# player in. The remaining districts will prepare when first seen.
const OPTIONAL_VIEW_BUDGET_MS = 8000

static func prepare(game):
    var window: Window = game.get_window()
    if window.has_meta(&"harbour_graphics_ready"): return
    JavaScriptBridge.eval("performance.mark('harbour-graphics-start'); window.dispatchEvent(new Event('harbour-graphics-start'))", true)
    var deadline := 0
    var camera: Camera3D = game.camera
    var opening := camera.transform
    var mode: int = game.process_mode
    game.process_mode = Node.PROCESS_MODE_DISABLED
    var focus := Vector3(game.focus.x, game.camera_height + 1.12, game.focus.y)
    var offset := opening.origin - focus
    var shot_cards = game.fire.effects.bursts.batch
    shot_cards.warm_material(camera)
    for step in 4:
        if step > 0 and Time.get_ticks_msec() >= deadline: break
        var rotation := Basis(Vector3.UP, step * PI * .5)
        camera.transform = Transform3D(rotation * opening.basis, focus + rotation * offset)
        game.profiles.update(game)
        await RenderingServer.frame_post_draw
        if step == 0:
            shot_cards.clear()
            deadline = Time.get_ticks_msec() + OPTIONAL_VIEW_BUDGET_MS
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
    JavaScriptBridge.eval("performance.measure('harbour-prepare-graphics','harbour-graphics-start'); window.dispatchEvent(new Event('harbour-graphics-ready'))", true)
