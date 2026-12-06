extends RefCounted

func click(g, pos, elapsed = 0., drag = Vector2.ZERO):
    var e = InputEventMouseButton.new()
    e.button_index = MOUSE_BUTTON_LEFT
    e.position = pos
    e.pressed = true
    g.orbit.press(e,g)
    g.orbit.pressed_at -= roundi(elapsed*1000.)
    if drag != Vector2.ZERO:
        var move = InputEventMouseMotion.new()
        move.relative = drag
        move.position = pos+drag
        g.orbit.motion(g,move)
        e.position += drag
    e.pressed = false
    g.orbit.release(g,e)

func press_key(g, key):
    var e = InputEventKey.new()
    e.keycode = key
    e.pressed = true
    g.orbit.unhandled(g,e)

func run(t):
    t.reset()
    var g = t.g
    var book = g.ui.journal
    var ring = g.ui.orders
    g.ui.hud.redraw()
    if g.ui.hud.size.y>=550 and g.ui.hud.size.x>=590:
        t.expect(g.ui.hud.scope.is_visible_in_tree(),"Street scope opens with the street HUD")
    g.follow=false
    g.ui.hud.scope.pressed.emit()
    t.expect(g.follow,"The street scope returns camera follow without cancelling orders")
    g.ui.hud.objective.pressed.emit()
    g.ui.hud.update_faces()
    t.expect(g.ui.buttons[g.active].activity==0,"The selected portrait shows the walk order")
    t.expect(g.pending=="waitress","The first objective can be played directly from the HUD")
    t.expect(g.ui.hud.objective.contact==g.L.CAST.find("waitress") and g.ui.buttons[g.active].status_line()=="To Inez","The ticket and selected operative identify the same contact")
    g.follow=false
    g.ui.hud.objective.pressed.emit()
    t.expect(g.follow and g.pending=="waitress","An order already underway follows its operative")
    g.cancel_talk()
    var at = g.people.nodes.waitress.position+Vector3.UP
    var old_camera = g.camera.transform
    g.camera.look_at_from_position(at+Vector3(0,1.2,2.8),at)
    var point = g.camera.unproject_position(at)
    click(g,point,.55)
    t.expect(ring.visible and ring.target == "waitress" and g.pending == "", "A steady hold previews the Fixer’s choices before anyone moves")
    press_key(g,KEY_X)
    t.expect(not g.fire.fighters["1"].armed, "The order strip consumes street shortcuts")
    press_key(g,KEY_ESCAPE)
    t.expect(not ring.visible and g.pending == "", "Escape cancels an unissued order")
    click(g,point,.6,Vector2(35,0))
    t.expect(not ring.visible and g.pending == "", "Dragging from a citizen pans without ordering")
    click(g,point)
    t.expect(g.pending == "waitress" and g.fire.fighters["1"].order == "", "A single click calmly approaches a civilian")
    t.until(func():return g.speaker == "waitress","One click reaches Inez")
    t.expect("waitress" in g.mission.unread, "Meeting creates an unread portrait")
    press_key(g,KEY_2)
    t.expect(g.mission.tray and g.active==1 and not g.ui.dialogue.visible,"Number two accepts the tray without reselecting the squad")
    g.follow = false
    press_key(g,KEY_3)
    t.expect(g.active==2 and not g.follow,"An operative can be selected while surveying another street")
    press_key(g,KEY_0)
    g.markers.update(.2)
    t.expect(g.markers.rings.all(func(r):return r.visible),"Whole-cell selection marks all four living agents")
    press_key(g,KEY_2)
    g.markers.update(.2)
    t.expect(g.markers.rings.filter(func(r):return r.visible).size()==1,"Solo selection marks one agent")
    g.ui.toggle_scan()
    t.expect(g.ui.scan_visible(),"Contacts can be shown without holding a key")
    g.markers.update(.2)
    var marked = g.markers.tags.values().filter(func(tag):return tag.visible)
    t.expect(marked.size()>0 and marked.size()<=6 and not g.markers.tags.councillor.visible,"Scan labels nearby people without giving away Popovic")
    press_key(g,KEY_M)
    g.markers.update(.2)
    t.expect(g.markers.tags.values().all(func(tag):return not tag.visible),"Opening the map clears street labels")
    t.expect(g.ui.rail_map.visible and not g.ui.scan_visible(),"Rail map suppresses tactical labels")
    press_key(g,KEY_ESCAPE)
    g.ui.toggle_scan()
    g.ui.toggle_journal()
    g.ui.toggle_journal()
    t.expect("waitress" in g.mission.unread, "Closing the journal preserves unread portraits")
    t.talk("clerk","relay")
    g.ui.toggle_journal()
    t.expect(book.section == "People" and book.grid.get_child_count() == 2, "Only the two met residents have cards")
    book.read_file("clerk")
    t.expect("clerk" not in g.mission.unread and "waitress" in g.mission.unread, "Reading a dossier clears only its own tag")
    var before = g.location("1")
    g.ui.locate("clerk")
    t.expect(not g.follow and g.focus.distance_to(g.location("clerk")) < .1 and g.location("1")==before and g.pending=="", "Locate moves the camera alone")
    var m = g.mission
    book.compose("clerk")
    t.expect(book.visible and m.crossing.via == "", "A favour previews the messenger and destination before committing")
    book.set_place("dispatch")
    book.commit_request()
    t.expect(m.crossing.via == "clerk" and m.crossing.active_passage() == "", "Indirect request first goes to dispatch")
    var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
    g.apply_snapshot(saved)
    g.advance(3.1)
    t.expect(m.crossing.active_passage() == "dispatch" and m.crossing.witnesses == ["clerk"], "Saved relay reaches the porter without identifying the cell")
    var lane = g.world.traffic
    lane.update_signals(12.,[],m.crossing.active_passage())
    for c in lane.crossings:
        if c.passage in ["records","dispatch"]:
            t.expect(c.hold == (c.passage == "dispatch"), "Only the requested crossing holds road traffic")
    book.recall()
    t.expect(m.crossing.via == "" and m.crossing.witnesses == ["clerk"], "Recall restores natural signals and retains the witness")
    book.read_file("waitress")
    press_key(g,KEY_ESCAPE)
    t.expect(book.visible and book.person == "", "Escape from a file returns to the portrait index")
    press_key(g,KEY_J)
    t.reset()
    g.mission.discover("porter")
    book.compose("porter")
    book.commit_request()
    t.expect(g.mission.crossing.active_passage()=="records" and g.mission.crossing.witnesses==["porter"], "Direct order names the cell to the porter")
    var legacy = g.snapshot()
    legacy.story.erase("crossing")
    g.apply_snapshot(legacy)
    t.expect(g.mission.crossing.via == "" and g.mission.crossing.witnesses.is_empty(), "An older save loads without fabricating a request")
    book.hide()
    ring.dismiss()
    g.camera.transform = old_camera
    t.reset()
    print("OFFICE STREET ORDERS ", t.errors)
