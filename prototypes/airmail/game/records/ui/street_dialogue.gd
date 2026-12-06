extends PanelContainer

const S = preload("res://records/ui/field_style.gd")
const TERMS = {
    "tray":"Take the lunch tray", "return":"Return tray  ·  +$1",
    "relay":"Send docket via porter", "direct":"Private pickup  ·  $2",
    "correct":"Correct the pickup record", "escort":"Offer Popovic a ride", "leave":"Open the car door",
    "restore":"Resume live picture", "hold":"Hold camera picture", "lamps_on":"Lights on",
    "lamps_off":"Lights off", "soda":"Buy Sunpop  ·  $1"
}
var ui
var rows = VBoxContainer.new()
var replies = []
var keys = []

func build(host):
    ui = host
    host.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    grow_vertical = Control.GROW_DIRECTION_BEGIN
    add_theme_stylebox_override("panel",S.plate(S.SHELL,S.AMBER,11,2))
    add_child(rows)
    rows.add_theme_constant_override("separation",6)
    host.root.resized.connect(layout)
    layout()
    hide()

func layout():
    var half = minf(313., (ui.root.size.x-22.)*.5)
    custom_minimum_size.x = half*2.
    offset_left = -half
    offset_right = half
    offset_bottom = -14 if ui.root.size.y>440 else -8
    offset_top = offset_bottom
    if visible: reset_size.call_deferred()

func open_for(id, words):
    ui.hud.notice.hide()
    ui.clean(rows)
    replies.clear()
    keys.clear()
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation",10)
    rows.add_child(row)
    if id in ui.L.CAST:
        var face = TextureRect.new()
        face.texture = ui.portrait(id)
        face.custom_minimum_size = Vector2(59,59)
        face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        row.add_child(face)
    var speech = VBoxContainer.new()
    speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    speech.add_theme_constant_override("separation",-2)
    row.add_child(speech)
    var title = HBoxContainer.new()
    speech.add_child(title)
    S.type_line(title,ui.game.mission.name_of(id),18,S.AMBER,S.HEAVY)
    title.add_spacer(false)
    if id in ui.L.CAST:
        var file = S.field_button(title,"",preload("res://records/ui/papers.png"),ui.open_speaker_file.bind(id))
        file.tooltip_text = "Open contact file"
    var close = S.field_button(title,"×",null,ui.close_talk)
    close.tooltip_text = "Leave   ·   Esc"
    var line = S.type_line(speech,words,16,S.IVORY)
    line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var g = ui.game
    var service = g.world.streets.cabinet.service
    if id=="cabinet" and service.pending_verb!="":
        line.text = ["The Tech is turning the camera selector.","The Tech is throwing the entrance light switch.","The Tech is setting the dispatch dial."][service.circuit]
    else:
        var choices = GridContainer.new()
        choices.columns = 2
        rows.add_child(choices)
        if id in g.nav.controls and g.active!=2:
            add_reply(choices,"Call Tech","Bring the Tech to this circuit.",g.choose.bind(id,"tech"))
        else:
            for item in g.mission.choices(id):
                var verb = item[0]
                var text = TERMS.get(verb,item[1])
                if verb=="front": text = "Cover $1  ·  Inez calls Arthur" if g.mission.balance else "Carry tray for Inez’s call"
                if verb=="work_order": text = "Resume patrol rounds" if g.mission.service_patrol else "Send patrol to dispatch"
                if verb=="direct": text = "Pay $2  ·  Driver records your name"
                add_reply(choices,text,item[1],g.choose.bind(id,verb))
            if g.mission.crossing.can_send(g,id):
                add_reply(choices,"Ask a favour…","Arrange a pedestrian crossing hold.",ui.journal.compose.bind(id))
        choices.visible = not keys.is_empty()
    show()
    layout()

func add_reply(parent, text, hint, fn):
    var number = replies.size()+1
    replies.append(fn)
    var b = S.field_button(parent,"%d   %s" % [number,text],null,activate.bind(number-1))
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    b.tooltip_text = hint
    keys.append(b)

func activate(index):
    if visible and index>=0 and index<replies.size(): replies[index].call()
