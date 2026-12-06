extends RefCounted

const SURFACE = Color("#24272d")
const CARD = Color("#30343b")
const TEXT = Color("#faf4e7")
const MUTED = Color("#c7c2b8")
const RULE = Color("#595b62")
const GOLD = Color("#f4c87a")
const HEAVY = preload("res://records/ui/jost-semibold.ttf")
const BODY = preload("res://arrival/jost.ttf")
const PORTRAITS = preload("res://records/ui/contact-portraits.webp")
const CAST = ["waitress", "guard", "driver", "councillor", "clerk", "porter"]

static func plate(ground, edge, margin = 0, radius = 4):
    var style = StyleBoxFlat.new()
    style.bg_color = ground
    style.border_color = edge
    style.set_border_width_all(1 if edge != ground else 0)
    style.set_corner_radius_all(radius)
    style.set_content_margin_all(margin)
    return style

static func type_line(parent, words, px, colour, face = BODY):
    var label = Label.new()
    label.text = words
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font", face)
    label.add_theme_font_size_override("font_size", px)
    label.add_theme_color_override("font_color", colour)
    parent.add_child(label)
    return label

static func rule(parent):
    var line = ColorRect.new()
    line.color = RULE
    line.custom_minimum_size.y = 1
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(line)

static func skin(b, light, current = false):
    var fg = TEXT if light and not current else SURFACE
    var bg = CARD if light and not current else GOLD
    var normal = plate(bg, RULE if light and not current else bg, 5)
    normal.set_content_margin(SIDE_LEFT,10)
    normal.set_content_margin(SIDE_RIGHT,10)
    b.add_theme_stylebox_override("normal",normal)
    var hover = normal.duplicate()
    hover.bg_color = Color("#46484f") if light and not current else Color("#ffda9a")
    b.add_theme_stylebox_override("hover",hover)
    b.add_theme_stylebox_override("pressed",hover)
    b.add_theme_color_override("font_color",fg)
    b.add_theme_color_override("font_focus_color",fg)
    b.add_theme_color_override("font_hover_color",fg)
    b.add_theme_color_override("font_pressed_color",fg)
    var focus = normal.duplicate()
    focus.draw_center = false
    focus.border_color = Color("#ec8c45")
    focus.set_border_width_all(2)
    b.add_theme_stylebox_override("focus",focus)

static func button(parent, words, callback, light = false):
    var b = Button.new()
    b.text = words
    b.add_theme_font_override("font",HEAVY)
    b.add_theme_font_size_override("font_size",15)
    b.custom_minimum_size.y = 36
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    skin(b,light)
    b.pressed.connect(callback)
    parent.add_child(b)
    return b

static func portrait(id):
    var i = CAST.find(id)
    if i < 0: return null
    var texture = AtlasTexture.new()
    texture.atlas = PORTRAITS
    texture.region = Rect2((i % 3)*360, floori(i / 3.0)*360, 360, 360)
    texture.filter_clip = true
    return texture

static func photo(parent, texture, extent):
    var pic = TextureRect.new()
    pic.texture = texture
    pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pic.custom_minimum_size = extent
    pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    parent.add_child(pic)
    return pic
