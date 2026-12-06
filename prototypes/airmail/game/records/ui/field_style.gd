extends RefCounted

const INK = Color("#173532")
const GREEN = Color("#214841")
const PAPER = Color("#f2e8d1")
const PALE = Color("#d1b784")
const BRASS = Color("#dfb86f")
const MUTED = Color("#676852")
const SHELL = Color("#122329")
const RAISED = Color("#24383b")
const IVORY = Color("#fff3d7")
const AMBER = Color("#ffc456")
const ALARM = Color("#ff815e")
const EDGE = Color("#75817a")
const HEAVY = preload("res://records/ui/jost-semibold.ttf")
const FONT = preload("res://arrival/jost.ttf")
const HEADLINE = preload("res://records/ui/crimson-semibold-italic.ttf")
const LACQUER = Color("#102b2b")
const LIVE = Color("#81ecdd")

static func plate(ground: Color, border: Color, margin: int, radius: int = 3):
    var style = StyleBoxFlat.new()
    style.bg_color = ground
    style.border_color = border
    style.set_border_width_all(1)
    style.set_content_margin_all(margin)
    style.set_corner_radius_all(radius)
    return style

static func title_font():
    var face = SystemFont.new()
    face.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman"])
    return face

static func type_line(parent, words: String, px: int, colour: Color, face: Font = null):
    var text_label = Label.new()
    text_label.text = words
    text_label.add_theme_font_size_override("font_size", px)
    text_label.add_theme_font_override("font", face if face else FONT)
    text_label.add_theme_color_override("font_color", colour)
    text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(text_label)
    return text_label

static func button(parent, words: String, callback: Callable, light: bool = false):
    var item = Button.new()
    item.text = words
    item.add_theme_font_override("font", FONT)
    item.add_theme_font_size_override("font_size", 15)
    var bg = Color("#ebdfc5") if light else GREEN
    var fg = INK if light else PAPER
    item.add_theme_stylebox_override("normal", plate(bg, Color("#a49069"), 7))
    item.add_theme_stylebox_override("hover", plate(Color("#fff3d5") if light else Color("#365b50"), BRASS, 7))
    item.add_theme_stylebox_override("pressed", plate(Color("#d5c29d") if light else INK, BRASS, 7))
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(state, fg)
    item.custom_minimum_size.y = 36
    item.pressed.connect(callback)
    parent.add_child(item)
    return item

static func rail_skin(start_margin: float, end_margin: float):
    var skin = plate(LACQUER, Color("#d5c8a9"), 0, 12)
    skin.corner_detail = 2
    skin.shadow_color = Color("#0a1b2390")
    skin.shadow_size = 2
    skin.shadow_offset = Vector2(0, 1)
    skin.set_content_margin(SIDE_LEFT, start_margin)
    skin.set_content_margin(SIDE_RIGHT, end_margin)
    skin.set_content_margin(SIDE_TOP, 2)
    skin.set_content_margin(SIDE_BOTTOM, 2)
    return skin

# Slim metal edges and one lit edge keep field instruments legible in sun and shade.
static func instrument(selected = false):
    var skin = plate(RAISED if selected else SHELL, AMBER if selected else EDGE, 6, 2)
    skin.border_width_bottom = 3 if selected else 1
    return skin

static func field_button(parent, words, picture, fn):
    var b = Button.new()
    b.text = words
    b.icon = picture
    b.add_theme_font_override("font",HEAVY)
    b.add_theme_font_size_override("font_size",14)
    b.add_theme_color_override("font_color",IVORY)
    b.add_theme_color_override("icon_normal_color",IVORY)
    b.add_theme_constant_override("icon_max_width",20)
    b.add_theme_constant_override("h_separation",5)
    b.add_theme_stylebox_override("normal",instrument())
    b.add_theme_stylebox_override("hover",instrument(true))
    b.add_theme_stylebox_override("pressed",plate(RAISED,AMBER,6))
    b.custom_minimum_size.y = 36
    b.focus_mode = Control.FOCUS_NONE
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    b.pressed.connect(fn)
    parent.add_child(b)
    return b
