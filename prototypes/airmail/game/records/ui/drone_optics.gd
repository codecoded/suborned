extends SubViewport

# This layer carries the squad's selection rings, captions and through-wall profiles.
const SQUAD_LAYER = 1 << 19
const RECEIVER_SIZE = Vector2i(384,216)
const PILOT_HZ = 20.
const HOVER_HZ = 8.
var lens = Camera3D.new()
var until_frame = 0.
var large = false

func setup(world):
    world_3d = world
    size = RECEIVER_SIZE
    render_target_update_mode = UPDATE_DISABLED
    gui_disable_input = true
    positional_shadow_atlas_size = 0
    msaa_3d = Viewport.MSAA_DISABLED
    mesh_lod_threshold = 2.5
    lens.fov = 69.
    lens.near = .12
    lens.far = 112.
    lens.cull_mask = 1
    add_child(lens)
    lens.current = true

func configure(enlarged: bool, extent: Vector2):
    large = enlarged
    var width = clampi(roundi(extent.x / 16.), 24, 72) if large else 24
    var pixels = Vector2i(width*16,width*9)
    if size != pixels: size = pixels
    until_frame = 0.

func suspend():
    render_target_update_mode = UPDATE_DISABLED
    until_frame = 0.

func tick(dt: float, pilot: bool):
    if large:
        render_target_update_mode = UPDATE_ALWAYS
        return
    until_frame -= dt
    if until_frame <= 0.:
        render_target_update_mode = UPDATE_ONCE
        var interval = 1. / (PILOT_HZ if pilot else HOVER_HZ)
        until_frame = interval - fmod(-until_frame,interval)
