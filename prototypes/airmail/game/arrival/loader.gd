extends CanvasLayer

const DISTRICT = "res://records/office.tscn"
const WIDE = "res://arrival/harbour-wide.webp"
const TALL = "res://arrival/cell-portrait.webp"
const WORDMARK = preload("res://arrival/wordmark.png")
const JOST = preload("res://arrival/jost.ttf")
const CREAM = Color("#f7f4ec")
const DIM = Color("#c0d6d2")
const INK = Color("#0b1615")
const LIVE = Color("#60e0ea")

var frame: Control
var paper: TextureRect
var photograph: TextureRect
var scrim: TextureRect
var title: TextureRect
var line: Label
var percent: Label
var stamp: Label
var track: ColorRect
var fill: ColorRect
var cap: ColorRect
var retry: Button
var requested = false
var tall = false
var highest = 0.
var play_aspect

func _ready():
    set_process(false)
    if DisplayServer.get_name() == "headless" or OS.has_feature("web") or "--office-test" in OS.get_cmdline_user_args():
        get_tree().call_deferred("change_scene_to_file", DISTRICT)
        return
    var window = get_window()
    play_aspect = window.content_scale_aspect
    window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
    frame = Control.new()
    paper = TextureRect.new()
    photograph = TextureRect.new()
    scrim = TextureRect.new()
    title = TextureRect.new()
    line = Label.new()
    percent = Label.new()
    stamp = Label.new()
    track = ColorRect.new()
    fill = ColorRect.new()
    cap = ColorRect.new()
    retry = Button.new()
    add_child(frame)
    frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    frame.mouse_filter = Control.MOUSE_FILTER_STOP
    frame.clip_contents = true
    for image in [paper, photograph, scrim, title]:
        image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        image.mouse_filter = Control.MOUSE_FILTER_IGNORE
        frame.add_child(image)
    paper.texture = gradient([0.,.42,.70,1.],[Color("#152c35"),Color("#233a41"),Color("#142625"),INK])
    scrim.texture = gradient([0.,.34,.72,1.],[Color(INK,.50),Color(INK,0.),Color(INK,0.),Color(INK,.72)])
    title.texture = WORDMARK
    title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    for label in [line,percent,stamp]:
        label.add_theme_font_override("font",JOST)
        label.add_theme_color_override("font_color",CREAM)
        label.add_theme_color_override("font_shadow_color",Color(INK,.8))
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        frame.add_child(label)
    percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    stamp.modulate = DIM
    stamp.text = "The Handover · Build " + str(ProjectSettings.get_setting("application/config/version","1.0"))
    frame.add_child(track)
    track.add_child(fill)
    fill.add_child(cap)
    track.color = Color(INK,.75)
    fill.color = LIVE
    cap.color = CREAM
    cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(retry)
    retry.text = "Try again"
    retry.add_theme_font_override("font",JOST)
    retry.hide()
    retry.pressed.connect(retry_load)
    line.text = "LOADING  ·  HARBOUR DISTRICT"
    frame.resized.connect(layout)
    layout()
    # Give the picture a drawn frame before asking for the district and its dependencies.
    await RenderingServer.frame_post_draw
    request_city()

func gradient(stops, colors):
    var ramp = Gradient.new()
    ramp.offsets = PackedFloat32Array(stops)
    ramp.colors = PackedColorArray(colors)
    var texture = GradientTexture2D.new()
    texture.gradient = ramp
    texture.width = 2
    texture.height = 128
    texture.fill_from = Vector2.ZERO
    texture.fill_to = Vector2.DOWN
    return texture

func layout():
    var view = frame.size
    if view.x < 1. or view.y < 1.: return
    var unit = view.y / 1080.
    var edge = clampf(64.*unit,19.,120.)
    var portrait = view.x <= view.y
    if photograph.texture == null or tall != portrait:
        tall = portrait
        photograph.texture = load(TALL if tall else WIDE)
    paper.size = view
    scrim.size = view
    scrim.visible = not tall
    if tall:
        photograph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        photograph.size = Vector2(view.x,minf(view.y*.79,view.x*1.20))
        photograph.position = Vector2(0.,view.y*.48-photograph.size.y*.5)
    else:
        photograph.stretch_mode = TextureRect.STRETCH_SCALE
        var source = photograph.texture.get_size()
        photograph.size = source*maxf(view.x/source.x,view.y/source.y)
        photograph.position = (view-photograph.size)*Vector2(.5,.05)
    var width = minf(view.x*.58,350.*unit) if tall else minf(view.x*.33,398.*unit)
    title.size = Vector2(width,width*WORDMARK.get_height()/WORDMARK.get_width())
    title.position = Vector2(edge,view.y*.06) if tall else Vector2(view.x*.5+photograph.size.x*.07,43.*unit)
    var label_size = clampi(roundi(15.5*unit),11,24)
    line.add_theme_font_size_override("font_size",label_size)
    percent.add_theme_font_size_override("font_size",label_size)
    stamp.add_theme_font_size_override("font_size",clampi(roundi(12.5*unit),10,18))
    var bottom = maxf(22.,view.y*.04) if tall else maxf(12.,25.*unit)
    var width_inside = view.x-edge*2.
    stamp.size = Vector2(width_inside,stamp.get_minimum_size().y)
    stamp.position = Vector2(edge,view.y-bottom-stamp.size.y)
    track.size = Vector2(width_inside,clampf(5.*unit,3.,8.))
    track.position = Vector2(edge,stamp.position.y-clampf(18.*unit,7.,28.)-track.size.y)
    for label in [line,percent]:
        label.size = Vector2(width_inside,label.get_minimum_size().y)
        label.position = Vector2(edge,track.position.y-clampf(14.*unit,7.,24.)-label.size.y)
    retry.position = Vector2(edge,line.position.y-retry.size.y-9.)
    set_percent(highest)

func set_percent(value):
    highest = clampf(maxf(highest,value),0.,1.)
    fill.size = Vector2(track.size.x*highest,track.size.y)
    cap.size = Vector2(minf(fill.size.x,3.),fill.size.y)
    cap.position.x = fill.size.x-cap.size.x
    percent.text = str(floori(highest*100.))+"%"

func request_city():
    var error = ResourceLoader.load_threaded_request(DISTRICT, "PackedScene")
    if error != OK:
        show_error()
        return
    requested = true
    set_process(true)

func _process(_delta):
    if not requested: return
    var progress = []
    var status = ResourceLoader.load_threaded_get_status(DISTRICT,progress)
    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        if not progress.is_empty(): set_percent(progress[0])
        return
    requested = false
    set_process(false)
    if status != ResourceLoader.THREAD_LOAD_LOADED:
        show_error()
        return
    var scene = ResourceLoader.load_threaded_get(DISTRICT) as PackedScene
    if scene == null:
        show_error()
        return
    set_percent(1.)
    percent.hide()
    line.text = "LOADING  ·  OPENING DISTRICT"
    await RenderingServer.frame_post_draw
    var city = scene.instantiate()
    var initial_mode = city.process_mode
    city.process_mode = Node.PROCESS_MODE_DISABLED
    get_tree().root.add_child(city)
    get_tree().current_scene = city
    await RenderingServer.frame_post_draw
    line.text = "READY  ·  HARBOUR DISTRICT"
    percent.show()
    var reveal = create_tween()
    reveal.tween_interval(.15)
    reveal.tween_property(frame,"modulate:a",0.,.4).set_trans(Tween.TRANS_SINE)
    await reveal.finished
    get_window().content_scale_aspect = play_aspect
    city.process_mode = initial_mode
    queue_free()

func show_error():
    line.text = "The Harbour could not open."
    track.hide()
    percent.hide()
    retry.show()
    layout()
    retry.grab_focus()

func retry_load():
    get_window().content_scale_aspect = play_aspect
    get_tree().reload_current_scene()
