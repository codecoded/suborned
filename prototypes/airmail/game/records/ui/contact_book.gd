extends ColorRect

const S = preload("res://records/ui/field_style.gd")
const MAST = preload("res://records/ui/harbour-mast.jpg")
# The public roles are what a player can establish on the street.
const ROLES = {"waitress":"Café waitress", "guard":"Public door guard", "clerk":"Dispatch clerk",
    "porter":"Loading porter", "driver":"Motor pool driver", "councillor":"District councillor", "car":"Getaway car"}
const PLACES = {"waitress":"Corner café", "guard":"Civic Records", "clerk":"Dispatch counter",
    "porter":"Loading doors", "driver":"Motor pool", "councillor":"Civic Records", "car":"Fountain Quay"}
const TABS = ["People", "Leads", "Requests", "Log"]
var ui
var book = PanelContainer.new()
var body = VBoxContainer.new()
var scroller = ScrollContainer.new()
var tabs = HBoxContainer.new()
var serif = S.title_font()
var district_time: Label
var footer: Label
var mast_title: Label
var paper_style = S.plate(S.PAPER, S.BRASS, 0, 2)
var index_style = S.plate(S.INK, S.BRASS, 0, 2)
var section = "People"
var contact = ""
var crossing_place = "records"
var person = ""
var revision = ""
var grid: GridContainer

func build(owner_ui):
    ui = owner_ui
    color = Color("#091d20b8")
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(book)
    book.add_theme_stylebox_override("panel", paper_style)
    var page = VBoxContainer.new()
    page.add_theme_constant_override("separation", 0)
    book.add_child(page)
    var mast = TextureRect.new()
    mast.texture = MAST
    mast.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    mast.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    mast.custom_minimum_size.y = 98
    mast.mouse_filter = Control.MOUSE_FILTER_IGNORE
    page.add_child(mast)
    var wash = TextureRect.new()
    var gradient = GradientTexture2D.new()
    gradient.gradient = Gradient.new()
    gradient.gradient.colors = PackedColorArray([Color("#092520ed"),Color("#0c2621a0"),Color("#122b2828")])
    gradient.gradient.offsets = PackedFloat32Array([0.,.46,1.])
    gradient.fill_to = Vector2.RIGHT
    gradient.width = 128
    gradient.height = 4
    wash.texture = gradient
    wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    mast.add_child(wash)
    wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var heading = HBoxContainer.new()
    mast.add_child(heading)
    heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    heading.offset_left = 20
    heading.offset_right = -15
    heading.alignment = BoxContainer.ALIGNMENT_CENTER
    var names = VBoxContainer.new()
    names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    names.add_theme_constant_override("separation", -3)
    heading.add_child(names)
    district_time = S.type_line(names, "", 12, S.PAPER)
    mast_title = S.type_line(names, "District journal", 32, Color.WHITE, serif)
    var close = S.button(heading, "Close  ×", ui.toggle_journal)
    close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var bar = PanelContainer.new()
    bar.add_theme_stylebox_override("panel", S.plate(S.INK, S.INK, 5, 0))
    page.add_child(bar)
    bar.add_child(tabs)
    for tab in TABS:
        var b = S.button(tabs, tab, browse.bind(tab))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var margins = MarginContainer.new()
    for side in ["left","right","top","bottom"]:
        margins.add_theme_constant_override("margin_"+side, 16)
    margins.size_flags_vertical = Control.SIZE_EXPAND_FILL
    page.add_child(margins)
    margins.add_child(scroller)
    scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroller.follow_focus = true
    scroller.add_child(body)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 8)
    var foot = PanelContainer.new()
    foot.add_theme_stylebox_override("panel", S.plate(S.INK, Color("#4e6558"), 6, 0))
    page.add_child(foot)
    footer = S.type_line(foot, "", 12, S.PALE)
    resized.connect(layout)
    layout()
    hide()

func layout():
    var desired = Vector2(700,528)
    if section=="People" and person=="":
        var count = ui.game.mission.met.size()
        desired.x = clampf(36.+128.*count,448.,700.)
        var columns = maxi(1,floori((minf(desired.x,size.x-24.)-28.)/128.))
        desired.y = 220.+maxi(1,ceili(float(count)/columns))*156.
    var extent = (size - Vector2(24,24)).min(desired).max(Vector2(1,1))
    book.position = ((size - extent) * .5).floor()
    book.size = extent
    if is_instance_valid(grid): grid.columns = maxi(1, floori((extent.x - 28.) / 130.))

func open():
    show()
    browse("People" if not ui.game.mission.met.is_empty() else "Leads")

func browse(tab):
    section = tab
    contact = ""
    person = ""
    ui.reset_pending = false
    scroller.scroll_vertical = 0
    refresh()

func back():
    if contact != "": browse("Requests")
    elif person != "": browse("People")
    else: ui.toggle_journal()

func read_file(id):
    if id not in ui.game.mission.met: return
    show()
    section = "People"
    contact = ""
    person = id
    scroller.scroll_vertical = 0
    ui.game.mission.unread.erase(id)
    ui.game.save_game()
    refresh()
    ui.redraw()

func stamp():
    var m = ui.game.mission
    return str([m.phase, m.leg, m.balance, m.met, m.unread, m.heard_from, m.history, m.tray, m.recorded_at, m.shift_passed, m.crossing.via, m.crossing.active_passage(), m.crossing.witnesses])

func refresh_if_changed():
    district_time.text = "HARBOUR DISTRICT   /   "+ui.time.text+"    ·    Cell purse  $"+str(ui.game.mission.balance)
    if stamp() != revision: refresh()

func refresh():
    var m = ui.game.mission
    revision = stamp()
    layout()
    var index = section == "People" and person == ""
    book.add_theme_stylebox_override("panel", index_style if index else paper_style)
    mast_title.text = m.name_of(person) if person != "" else ("City contacts" if index else {"Leads":"Street leads","Requests":"Citizen requests","Log":"Shift log"}.get(section,"District journal"))
    footer.text = "  %d %s    ·    %d unread" % [m.met.size(),"contact" if m.met.size()==1 else "contacts",m.unread.size()]
    district_time.text = "HARBOUR DISTRICT   /   "+ui.time.text+"    ·    Cell purse  $"+str(m.balance)
    for i in TABS.size():
        var b = tabs.get_child(i)
        b.text = TABS[i]+("  ·  %d" % m.unread.size() if i == 0 and not m.unread.is_empty() else "")
        b.add_theme_stylebox_override("normal", S.instrument(TABS[i] == section))
    grid = null
    ui.clean(body)
    if contact != "":
        request_form()
        return
    if person != "":
        dossier(person)
        return
    match section:
        "People": people()
        "Leads": leads()
        "Requests": requests()
        "Log": log_page()

func heading(words):
    return S.type_line(body, words, 24, S.INK, serif)

func copy_line(parent, words, small = false):
    var line = S.type_line(parent, words, 14 if small else 16, S.MUTED if small else S.INK)
    line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return line

func people():
    var m = ui.game.mission
    if m.met.is_empty():
        S.type_line(body, "Talk to someone in the street to open their file.", 16, S.PAPER)
        S.button(body, "Look up a lead", browse.bind("Leads"))
        return
    grid = GridContainer.new()
    grid.columns = maxi(1,floori((book.size.x - 28.) / 130.))
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    body.add_child(grid)
    var ordered = m.unread.duplicate()
    for id in m.met:
        if id not in ordered: ordered.append(id)
    for id in ordered:
        if id not in m.met or id not in ROLES: continue
        var card = S.button(grid, "", read_file.bind(id))
        card.custom_minimum_size = Vector2(120, 148)
        card.tooltip_text = "Open "+m.name_of(id)+"’s file"
        var photo = TextureRect.new()
        photo.texture = ui.portrait(id)
        photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        photo.position = Vector2(3,3)
        photo.size = Vector2(114,99)
        photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
        card.add_child(photo)
        if id in m.unread:
            var flag = PanelContainer.new()
            flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
            flag.add_theme_stylebox_override("panel",S.plate(S.BRASS,S.BRASS,1,0))
            flag.position = Vector2(3,3)
            card.add_child(flag)
            S.type_line(flag," NEW ",11,S.INK)
        var fullname = m.name_of(id)
        var given = S.type_line(card,fullname.get_slice(" ",0),13,S.PAPER)
        given.position = Vector2(7,103)
        var surname = S.type_line(card,fullname.substr(fullname.find(" ")+1),16,S.PAPER,serif)
        surname.position = Vector2(7,119)

func photograph(parent, id, extent):
    var photo = TextureRect.new()
    photo.texture = ui.portrait(id)
    photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    photo.custom_minimum_size = extent
    photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(photo)

func reference(id):
    return "Your cell" if id == "cell" else (ui.game.mission.name_of(id) if id in ui.game.mission.met or id == "councillor" else ROLES[id])

func dossier(id):
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    body.add_child(row)
    photograph(row, id, Vector2(88, 101))
    var notes = VBoxContainer.new()
    notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    notes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(notes)
    var m = ui.game.mission
    S.type_line(notes, "USUALLY AT  ·  "+PLACES[id].to_upper(), 12, S.MUTED)
    var title = S.type_line(notes, m.name_of(id), 24, S.INK, serif)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    copy_line(notes, ROLES[id])
    if m.statements.has(id):
        S.type_line(body, "Last conversation", 17, S.INK, serif)
        copy_line(body, "“"+m.statements[id]+"”")
    if id in m.known: copy_line(body, "Can identify the operative who made the request.")
    elif m.heard_from.has(id): copy_line(body, "Heard the request from "+reference(m.heard_from[id])+".")
    for to in m.heard_from:
        if m.heard_from[to] == id: copy_line(body, "Passed word to "+reference(to)+".")
    if id in m.crossing.witnesses: copy_line(body, "Knows your cell asked for a pedestrian hold.")
    var actions = HFlowContainer.new()
    body.add_child(actions)
    S.button(actions, "‹  People", browse.bind("People"), true)
    var present = ui.game.fire.alive(id) and not (id == "councillor" and m.phase == "safe")
    if present:
        S.button(actions, "Locate", ui.locate.bind(id), true)
        S.button(actions, "Walk to meet", ui.go_to.bind(id))
        if m.crossing.can_send(ui.game, id): S.button(actions, "Ask a favour", compose.bind(id))
    else: copy_line(body, "Safe in the getaway car." if id == "councillor" else "Incapacitated.")

func leads():
    heading("The handover")
    copy_line(body, ui.game.mission.goal())
    var ids = ["waitress", "clerk", "driver"]
    var m = ui.game.mission
    if m.phase == "meet": ids.push_front("councillor")
    if m.phase == "escort": ids.push_front("car")
    for id in ids:
        var row = HBoxContainer.new()
        body.add_child(row)
        var words = PLACES[id] + "   ·   " + (m.name_of(id) if id in m.met else ROLES[id])
        var lead = copy_line(row, words)
        lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        S.button(row, "Locate", ui.locate.bind(id), true)
        var visit = S.button(row, "Visit", ui.go_to.bind(id))
        visit.disabled = not ui.game.fire.alive(id) or ui.game.fire.wiped()

func compose(id):
    if not ui.game.mission.crossing.can_send(ui.game, id): return
    ui.close_talk()
    show()
    section = "Requests"
    person = ""
    contact = id
    crossing_place = "records"
    scroller.scroll_vertical = 0
    refresh()

func request_form():
    var m = ui.game.mission
    heading("Hold a crossing")
    copy_line(body, "The porter can hold the pedestrian signal while vehicles clear the crossing.")
    var route = "Your cell   →   "+reference(contact)
    if contact == "clerk": route += "   →   "+reference("porter")
    copy_line(body, route)
    var identity = "The porter will know your cell asked."
    if contact == "clerk":
        identity = "The clerk can identify you. The porter will hear the request from dispatch."
    copy_line(body, identity+"  ·  No fee.", true)
    var destinations = HFlowContainer.new()
    body.add_child(destinations)
    for site in m.crossing.PLACES:
        S.button(destinations, m.crossing.PLACES[site], set_place.bind(site), site != crossing_place)
    var actions = HFlowContainer.new()
    body.add_child(actions)
    S.button(actions, "Cancel", browse.bind("Requests"), true)
    var confirm = S.button(actions, "Ask for the hold", commit_request)
    confirm.disabled = not m.crossing.can_send(ui.game, contact)

func set_place(site):
    crossing_place = site
    refresh()

func commit_request():
    var m = ui.game.mission
    if m.crossing.send(ui.game, contact, crossing_place):
        ui.game.save_game()
        ui.game.feedback(m.note)
    browse("Requests")
    ui.redraw()

func recall():
    var m = ui.game.mission
    m.crossing.finish(ui.game)
    ui.game.save_game()
    ui.redraw()

func requests():
    var m = ui.game.mission
    var hold = m.crossing
    if hold.via != "":
        heading("Pedestrian hold")
        copy_line(body, hold.PLACES[hold.passage]+"   ·   "+("Awaiting the porter" if hold.remaining > 0. else "Pedestrian priority"))
        copy_line(body, "Your cell   →   "+reference(hold.via)+("   →   "+reference("porter") if hold.via == "clerk" else ""), true)
        var controls = HFlowContainer.new()
        body.add_child(controls)
        S.button(controls, "Locate crossing", ui.locate_crossing.bind(hold.passage), true)
        S.button(controls, "Call it off", recall)
    else:
        var contacts = hold.CONTACTS.filter(func(id): return hold.can_send(ui.game, id))
        if not contacts.is_empty():
            heading("Ask for a crossing hold")
            var choices = HFlowContainer.new()
            body.add_child(choices)
            for id in contacts: S.button(choices, "Ask "+reference(id), compose.bind(id), true)
    heading("The handover")
    copy_line(body, m.goal())
    if m.heard_from.is_empty(): copy_line(body, "No handover request has been passed on yet.", true)
    # Save files sort dictionary keys. Walk from the source to preserve who heard from whom.
    var senders = ["cell"]
    while not senders.is_empty():
        var sender = senders.pop_front()
        for to in m.heard_from:
            if m.heard_from[to] != sender: continue
            senders.append(to)
            var line = HBoxContainer.new()
            body.add_child(line)
            var entry = copy_line(line, reference(sender)+"   →   "+reference(to))
            entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            if to in m.met: S.button(line, "File", read_file.bind(to), true)
    if not m.known.is_empty(): copy_line(body, "Can identify the cell  ·  "+m.name_of(m.known[0]), true)
    if m.carbon_filed: copy_line(body, "Pickup book  ·  "+("corrected to a staff lift" if m.docket_corrected else "fare on record"), true)
    if m.tray: copy_line(body, "Open favour  ·  Return the café tray to dispatch for $1.")
    if not m.recorded_at.is_empty():
        var posts = m.recorded_at.map(func(id): return m.PANELS.get(id, id))
        copy_line(body, "Watch log  ·  "+", ".join(posts), true)

func log_page():
    heading("Recent events")
    var m = ui.game.mission
    for event in m.history: copy_line(body, event)
    if m.history.is_empty(): copy_line(body, "Your first exchange will be recorded here.", true)
    S.type_line(body, "Field controls", 19, S.INK, serif)
    copy_line(body, "Click to move, talk or enter. Hold a target for more orders. Hold Space to see nearby contacts. 1–4 selects an agent or a reply. 0 selects the cell. WASD pans, Q/E rotates and F follows. Scroll or pinch to zoom.", true)
    copy_line(body, "X draws, holsters or ceases fire. Hold the secondary button on a target to give a fire order.", true)
    S.button(body, "Confirm fresh shift" if ui.reset_pending else "Start a fresh shift", ui.reset, true)
