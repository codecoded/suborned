extends Button

const S = preload("res://records/ui/field_style.gd")
const STOCK = preload("res://records/ui/ticket-stock.webp")
const PRINTS = preload("res://records/ui/ticket-portraits.webp")
const FILE = preload("res://records/ui/papers.png")
const INK = Color("#193330")
var instruction = ""
var caption = "THE HANDOVER"
var contact = -1
var sender = -1
var credit = ""
var lines = PackedStringArray()
var font_size = 26
var narrow = false
var width_limit = 0.
var tracked: FontVariation
var travelling = false

func _ready():
    clip_contents = true
    focus_mode = Control.FOCUS_NONE
    mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        add_theme_stylebox_override(state, StyleBoxEmpty.new())
    tracked = FontVariation.new()
    tracked.base_font = S.HEAVY
    tracked.spacing_glyph = 2
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    button_down.connect(queue_redraw)
    button_up.connect(queue_redraw)

func set_instruction(words: String, available: float):
    if words == instruction and is_equal_approx(width_limit, available): return
    width_limit = available
    instruction = words
    narrow = available < 270.
    var inset = 48. if narrow else 82.
    font_size = 22 if narrow else 26
    var floor_size = 20 if narrow else 23
    if S.HEADLINE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,floor_size).x <= available-inset-23.:
        while font_size > floor_size and S.HEADLINE.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > available-inset-23.:
            font_size -= 1
    var extent = S.HEADLINE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    var w = ceilf(minf(available, maxf(192., inset+extent+30.)))
    # Preserve full instructions, including long and accented names, at smaller sizes.
    while true:
        lines.clear()
        var row = ""
        for word in words.split(" ", false):
            var next = word if row.is_empty() else row+" "+word
            if not row.is_empty() and S.HEADLINE.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > w-inset-22.:
                lines.append(row)
                row = word
            else: row = next
        if not row.is_empty(): lines.append(row)
        if lines.size() <= 2 or font_size<=17: break
        font_size -= 1
    if lines.size()==2 and " " not in lines[1] and " " in lines[0]:
        var split_at=lines[0].rfind(" ")
        var balanced=lines[0].substr(split_at+1)+" "+lines[1]
        if S.HEADLINE.get_string_size(balanced,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x <= w-inset-22.:
            lines[1]=balanced
            lines[0]=lines[0].left(split_at)
    size = Vector2(w, (60. if narrow else 72.) + (lines.size()-1)*(font_size+1.))
    queue_redraw()

func set_contacts(index, from_index, byline):
    if index == contact and from_index == sender and credit == byline: return
    contact = index
    sender = from_index
    credit = byline
    queue_redraw()

func print_face(index: int, centre: Vector2, radius: float):
    draw_circle(centre, radius+1.2, Color("#6c6c56"), true, -1., true)
    draw_texture_rect_region(PRINTS, Rect2(centre-Vector2.ONE*radius,Vector2.ONE*radius*2.),Rect2(index*120,0,120,120))

func _draw():
    if instruction.is_empty(): return
    var shift = Vector2(0, 1. if button_pressed else 0.)
    draw_set_transform(shift)
    draw_texture_rect(STOCK, Rect2(Vector2.ZERO, size), false)
    var ink = Color("#075a54") if is_hovered() else INK
    var radius = 15. if narrow else 24.5
    var centre = Vector2(25. if narrow else 41., size.y*.47)
    if sender >= 0 and contact >= 0 and not narrow:
        print_face(sender, centre+Vector2(-12,-5), radius*.76)
        print_face(contact, centre+Vector2(10,5), radius*.82)
    elif contact >= 0:
        print_face(contact,centre,radius)
    else:
        draw_circle(centre, radius, S.LACQUER, true, -1., true)
        draw_texture_rect(FILE,Rect2(centre-Vector2.ONE*radius*.54,Vector2.ONE*radius*1.08),false,S.IVORY)
    var start = 48. if narrow else 82.
    if not narrow:
        draw_dashed_line(Vector2(start-8.,8.),Vector2(start-8.,size.y-11.),Color("#9b9174"),1.,2.,true,true)
    var base = 17. if narrow else 21.
    draw_string(tracked, Vector2(start,base), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x-start-28., 9 if narrow else 10, ink)
    var rule_y = base+4.
    draw_line(Vector2(start,rule_y),Vector2(size.x-19.,rule_y),Color("#9b9379"),1.,true)
    var arrow = Vector2(size.x-21.+(2 if is_hovered() else 0),base-4.)
    if travelling:
        draw_arc(arrow,4.,0.,TAU,16,ink,1.2,true)
        draw_circle(arrow,1.6,ink,true,-1.,true)
    else:
        draw_polyline(PackedVector2Array([arrow+Vector2(-3,-4),arrow+Vector2(1,0),arrow+Vector2(-3,4)]),ink,1.8,true)
    var y = base+font_size+4.
    for row in lines:
        draw_string(S.HEADLINE,Vector2(start,y),row,HORIZONTAL_ALIGNMENT_LEFT,size.x-start-17.,font_size,ink)
        y += font_size+1.
