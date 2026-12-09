extends ColorRect

const S = preload("res://records/ui/contact_style.gd")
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
var district_time: Label
var footer: Label
var account: Label
var keys: Label
var mast_title: Label
var narrow = false
var section = "People"
var contact = ""
var crossing_place = "records"
var person = ""
var revision = ""
var grid: GridContainer

func build(owner_ui):
    ui = owner_ui
    color = Color("#15131499")
    ui.root.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(book)
    book.add_theme_stylebox_override("panel",S.plate(S.SURFACE,S.RULE,14,9))
    var page = VBoxContainer.new()
    page.add_theme_constant_override("separation",3)
    book.add_child(page)
    var header = HBoxContainer.new()
    page.add_child(header)
    var title_stack = VBoxContainer.new()
    title_stack.add_theme_constant_override("separation",0)
    title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title_stack)
    district_time = S.type_line(title_stack,"Cell journal",13,S.GOLD,S.HEAVY)
    mast_title = S.type_line(title_stack,"Contacts",34,S.TEXT,S.HEAVY)
    var close = S.button(header,"Close  ×",ui.toggle_journal,true)
    close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    page.add_child(tabs)
    tabs.add_theme_constant_override("separation",3)
    for tab in TABS: S.button(tabs,tab,browse.bind(tab),true)
    S.rule(page)
    scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroller.follow_focus = true
    page.add_child(scroller)
    scroller.add_child(body)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation",6)
    S.rule(page)
    var foot = HBoxContainer.new()
    page.add_child(foot)
    footer = S.type_line(foot,"",12,S.MUTED,S.HEAVY)
    footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    keys = S.type_line(foot,"1–4  Sections      J  Street       ",12,S.MUTED)
    account = S.type_line(foot,"",12,S.TEXT,S.HEAVY)
    resized.connect(layout)
    layout()
    hide()

func layout():
    var extent = (size - Vector2(18,18)).min(Vector2(820,540)).max(Vector2.ONE)
    var was_narrow = narrow
    narrow = extent.x < 568.
    mast_title.add_theme_font_size_override("font_size",26 if narrow else 34)
    keys.visible = not narrow
    book.size = extent
    book.position = ((size - book.size) * .5).floor()
    if is_instance_valid(grid): grid.columns = maxi(1,floori((extent.x-39.) / card_width()))
    if visible and narrow != was_narrow and not revision.is_empty(): refresh.call_deferred()

func card_width():
    if narrow: return 140.
    return 370. if ui.game.mission.file_ids().size() <= 2 else 254.

func open():
    show()
    browse("People" if not ui.game.mission.file_ids().is_empty() else "Leads")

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
    if not ui.game.mission.has_file(id): return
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
    return str([m.phase, m.leg, m.balance, m.met, m.unread, m.heard_from, m.history, m.scout_evidence, m.sightings,
        m.known, m.driver_helped, m.front_method, m.front_refused, m.tray, m.recorded_at, m.shift_passed,
        m.crossing.via, m.crossing.active_passage(), m.crossing.witnesses])

func refresh_if_changed():
    account.text = ui.time.text+"    /    $"+str(ui.game.mission.balance)
    if stamp() != revision: refresh()

func refresh():
    var m = ui.game.mission
    revision = stamp()
    layout()
    mast_title.text = {"People":"Contacts", "Leads":"Street leads", "Requests":"Requests", "Log":"Shift log"}[section]
    var count = m.file_ids().size()
    footer.text = "%d %s     /     %d NEW" % [count,"CONTACT" if count==1 else "CONTACTS",m.unread.size()]
    account.text = ui.time.text+"    /    $"+str(m.balance)
    for i in TABS.size():
        var b = tabs.get_child(i)
        b.tooltip_text = "%s  [%d]" % [TABS[i],i+1]
        b.text = TABS[i]+("  %d" % m.unread.size() if i == 0 and not m.unread.is_empty() else "")
        S.skin(b,true,TABS[i]==section)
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
    return S.type_line(body, words, 24, S.TEXT, S.HEAVY)

func copy_line(parent, words, small = false):
    var line = S.type_line(parent, words, 14 if small else 16, S.MUTED if small else S.TEXT)
    line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return line

func people():
    var m = ui.game.mission
    var files = m.file_ids()
    if files.is_empty():
        heading("The first contact")
        copy_line(body,"Scout the street or meet someone to open their file.")
        S.button(body,"Street leads  →",browse.bind("Leads"))
        return
    grid = GridContainer.new()
    grid.columns = maxi(1,floori((book.size.x-39.)/card_width()))
    grid.add_theme_constant_override("h_separation",10)
    grid.add_theme_constant_override("v_separation",10)
    body.add_child(grid)
    var ordered = m.unread.duplicate()
    for id in files:
        if id not in ordered: ordered.append(id)
    for id in ordered:
        if id not in files or id not in ROLES: continue
        var card = S.button(grid,"",read_file.bind(id),true)
        var w = card_width()-12.
        var h = mini(208,roundi(w*.84))
        card.custom_minimum_size = Vector2(w,h+61)
        var rollover = S.plate(Color("#41434b"),S.GOLD,4)
        card.add_theme_stylebox_override("hover",rollover)
        card.add_theme_stylebox_override("pressed",rollover)
        var name_on_file = file_name(id)
        card.tooltip_text = "Open file · "+name_on_file
        card.accessibility_name = card.tooltip_text
        var thumbnail = S.photo(card,S.portrait(id),Vector2(w-4,h))
        thumbnail.position = Vector2(2,2)
        var name_line = S.type_line(card,name_on_file,16 if narrow else 21,S.TEXT,S.HEAVY)
        name_line.position = Vector2(7,h+3)
        var job = S.type_line(card,PLACES[id] if name_on_file == ROLES[id] else ROLES[id],12,S.MUTED,S.HEAVY)
        job.position = Vector2(7,h+(30 if narrow else 38))
        if id in m.unread:
            var flag = S.type_line(card," NEW ",12,S.SURFACE,S.HEAVY)
            flag.add_theme_stylebox_override("normal",S.plate(S.GOLD,S.GOLD,1))
            flag.position = Vector2(w-38,3)

func reference(id):
    if id == "cell": return "Your cell"
    return ui.game.mission.name_of(id) if id == "councillor" else file_name(id)

func file_name(id):
    var m = ui.game.mission
    if id in m.met or (id=="councillor" and m.index_consulted): return m.name_of(id)
    if m.scout_evidence.get(id,{}).has("listen"):
        return m.name_of(id).get_slice(" ",0) if id == "waitress" else m.name_of(id).split(" ")[-1]
    if id == "guard" and m.scout_evidence.get("waitress",{}).has("listen"): return m.name_of(id).get_slice(" ",0)
    return ROLES[id]

func dossier(id):
    var row = HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    body.add_child(row)
    var side = 110 if narrow else 246
    S.photo(row,S.portrait(id),Vector2(side,side))
    var notes = VBoxContainer.new()
    notes.add_theme_constant_override("separation",4)
    notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(notes)
    var m = ui.game.mission
    copy_line(notes,PLACES[id].to_upper(),true)
    var title = S.type_line(notes,file_name(id),24 if narrow else 32,S.TEXT,S.HEAVY)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if file_name(id) != ROLES[id]: copy_line(notes,ROLES[id])
    if id=="councillor" and m.index_consulted: copy_line(notes,m.INDEX_CARD,true)
    var evidence = m.scout_evidence.get(id,{})
    for verb in ["watch","listen"]:
        if evidence.has(verb): copy_line(notes,evidence[verb],true)
    if m.statements.has(id):
        S.rule(notes)
        copy_line(notes,"“"+m.statements[id]+"”")
    if id in m.known: copy_line(notes,"Recognises the operative who made the request.",true)
    elif m.heard_from.has(id): copy_line(notes,"Heard the request from "+reference(m.heard_from[id])+".",true)
    for to in m.heard_from:
        if m.heard_from[to] == id: copy_line(notes,"Passed word to "+reference(to)+".",true)
    if id in m.crossing.witnesses: copy_line(notes,"Knows your cell asked for a pedestrian hold.",true)
    var actions = HFlowContainer.new()
    body.add_child(actions)
    S.button(actions, "‹  People", browse.bind("People"), true)
    var present = ui.game.fire.alive(id) and not (id == "councillor" and m.phase == "safe")
    if present:
        var met_person = id in m.met
        S.button(actions, "Locate" if met_person else ("Show last sighting" if m.sightings.has(id) else "Show usual post"), ui.locate.bind(id,not met_person), true)
        if met_person: S.button(actions, "Walk to meet", ui.go_to.bind(id))
        if m.crossing.can_send(ui.game, id): S.button(actions, "Ask a favour", compose.bind(id))
    else: copy_line(body, "Safe in the getaway car." if id == "councillor" else "Incapacitated.")

func leads():
    var line = HBoxContainer.new()
    line.add_theme_constant_override("separation",14)
    body.add_child(line)
    var mission_copy = VBoxContainer.new()
    mission_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    line.add_child(mission_copy)
    var m = ui.game.mission
    S.type_line(mission_copy,"THE HANDOVER" if m.handover_discovered() else "HARBOUR LEADS",13,S.GOLD,S.HEAVY)
    var goal = S.type_line(mission_copy,m.goal(),19 if narrow else 25,S.TEXT,S.HEAVY)
    goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    S.rule(body)
    var ids = ["waitress", "clerk", "driver"]
    if m.velvet.report()!="":
        S.type_line(body,"Velvet Set  ·  Fountain Quay",16,S.GOLD,S.HEAVY)
        copy_line(body,m.velvet.report(),true)
        if m.velvet.blocked() and ui.game.fire.alive("quay_captain"):
            S.button(body,"Locate the captain",ui.locate.bind("quay_captain"),true)
        elif m.velvet.active() and not m.velvet.bought_off and ui.game.fire.alive("quay_lookout"):
            S.button(body,"Locate the lookout",ui.locate.bind("quay_lookout"),true)
        if m.velvet.active() and (m.velvet.identified or m.velvet.challenged):
            var role="clerk" if m.velvet.relay=="" else "porter"
            S.button(body,"Locate dispatch" if role=="clerk" else "Locate the porter",ui.locate.bind(role),true)
    for role in m.DATA.data.scout_reads:
        var evidence = m.scout_evidence.get(role,{})
        if evidence.is_empty(): continue
        S.type_line(body,PLACES[role],16,S.GOLD,S.HEAVY)
        for verb in ["watch","listen"]:
            if evidence.has(verb): copy_line(body,("Seen  ·  " if verb=="watch" else "Overheard  ·  ")+evidence[verb],true)
    if m.has_file("guard"): ids.append("guard")
    if m.phase == "meet": ids.push_front("councillor")
    if m.phase == "escort": ids.push_front("car")
    for id in ids:
        var row = HBoxContainer.new()
        body.add_child(row)
        var words = PLACES[id] + "   ·   " + file_name(id)
        var lead = copy_line(row, words)
        lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        S.button(row, "Locate", ui.locate.bind(id,id not in m.met and id in m.DATA.data.scout_reads), true)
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
    heading("The handover" if m.handover_discovered() else "Street leads")
    copy_line(body, m.goal())
    if m.heard_from.is_empty() and m.handover_discovered(): copy_line(body, "Nobody has passed on a request yet.", true)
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
    if not m.known.is_empty():
        var names = m.known.map(func(id): return reference(id))
        copy_line(body, "Can identify the cell  ·  "+", ".join(names), true)
    if m.driver_helped: copy_line(body,"Lukac saw the Fixer. The garage holds its receipt. Dispatch has no passenger name.",true)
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
    S.type_line(body, "Field controls", 19, S.TEXT, S.HEAVY)
    copy_line(body, "Click to move, talk or enter. Shift-click a nearby pedestrian to see what they’re doing. Hold a target for more orders. Select the Scout and press R to find nearby voices. Select a ring to observe or listen. Space shows nearby contacts. 1–4 selects an agent or a reply. 0 selects the cell. WASD pans, Q/E rotates and F follows. Scroll or pinch to zoom.", true)
    copy_line(body, "X draws, holsters or ceases fire. Hold the secondary button on a target to give a fire order.", true)
    S.button(body, "Confirm fresh shift" if ui.reset_pending else "Start a fresh shift", ui.reset, true)
