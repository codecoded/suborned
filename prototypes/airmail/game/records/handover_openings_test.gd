extends RefCounted

const Mission = preload("res://records/office_mission.gd")

func run(t):
    var g = t.g
    t.reset()
    var m = g.mission
    var hint = g.ui.hud.objective_data()
    var bounds = g.L.Rooms.RECEPTION
    for interval in [94., 1., 3600., 7200.]: m.advance(interval)
    g.sync_goals()
    t.expect(m.shift_passed and bounds.has_point(g.location("councillor")) and m.targets.is_empty(), "Hours of exploration leave Popovic and his original inside Records")
    t.expect(not m.handover_discovered() and m.history.is_empty() and m.known.is_empty() and hint == g.ui.hud.objective_data(), "The bell grants no knowledge, trail or new objective")
    m.record_sighting("guard", g.people.nodes.guard.position)
    t.expect(m.has_file("guard") and not m.handover_discovered(), "Seeing a uniform opens a portrait without revealing the file")
    m.discover("guard")
    t.expect(m.handover_discovered() and m.goal().contains("original"), "Asking the guard provides a starting point after exploring")

    var old = JSON.parse_string(JSON.stringify(g.snapshot()))
    old.story.erase("incident_version")
    old.story.targets.councillor = [g.L.ANCHORS.late.x, g.L.ANCHORS.late.y]
    old.aims.councillor = old.story.targets.councillor
    old.actors.councillor = old.story.targets.councillor
    t.expect(g.apply_snapshot(old) and bounds.has_point(g.location("councillor")) and m.targets.is_empty() and not g.people.aims.has("councillor"), "A former clock-only dispatch order is removed on loading")
    t.expect(m.clock == old.story.clock and "guard" in m.met, "Migrating the old shift keeps elapsed time and contacts")

    t.reset()
    m = g.mission
    m.read_lead("waitress", "listen", 1)
    m.act("waitress", "pressure", 1)
    t.expect(not m.public_admission(), "A phone call alone does not empty the post")
    m.balance = 0
    t.expect(m.act("clerk", "relay", 1) and m.targets.has("guard"), "A second operative can arrange a free dispatch pickup while Arthur is walking")
    m.arrived("guard")
    t.expect(m.route == "dispatch" and m.leg == 0 and not m.targets.has("councillor"), "Arthur visiting Inez cannot divert the dispatch order")
    m.arrived("clerk")
    m.arrived("porter")
    m.advance(m.visit_terms.stay_seconds + 1.)
    m.arrived("guard")
    m.arrived("councillor")
    t.expect(m.front_refused and m.phase == "meet" and m.heard_from.get("councillor") == "driver" and m.known == ["waitress", "clerk"], "Arthur's return keeps the pickup and only firsthand contacts identify the cell")

    t.reset()
    m = g.mission
    var guard = g.people.nodes.guard
    guard.position = g.people.place(g.L.ANCHORS.guard + Vector2(3.5,0))
    g.sync_access()
    t.expect(m.public_admission() and m.heard_from.is_empty(), "A physically empty post grants access with no social introduction")
    g.people.nodes["0"].position = g.people.place(g.L.ANCHORS.reading)
    guard.position = g.people.place(g.L.ANCHORS.guard)
    g.sync_access()
    t.expect(not m.public_admission() and not g.people.walk("2",g.L.ANCHORS.reading), "Arthur denies a new arrival while an operative is still inside")
    t.expect(g.people.walk("0",g.L.Rooms.OUTSIDE.records_door), "An operative already inside has a path out through the wicket")
    t.expect(not m.act("councillor","take",3), "A staffed post prevents taking Popovic")
    g.fire.health.guard = 0
    g.sync_access()
    t.expect(not m.act("councillor","take",1), "The Fixer cannot take custody at an uncovered post")
    g.select(3,false)
    t.expect(t.talk("councillor","take") and m.route == "office" and m.escort == 3, "The Enforcer can physically reach and take Popovic at Records")
    t.expect(not m.act("car","leave",1) and m.known == ["councillor"], "Custody belongs to the Enforcer and Popovic remembers seeing the cell")
    var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
    t.expect(g.apply_snapshot(saved) and m.phase == "escort" and m.route == "office" and not m.post_staffed, "Restoring custody keeps the injured guard and escort")
    g.approach("car")
    t.until(func(): return g.speaker == "car" and g.location("councillor").distance_to(g.L.ANCHORS.car) < 2.55, "The Enforcer brings Popovic from reception to the getaway")
    if m.velvet.blocked():
        g.choose("car","sign_receipt")
        t.expect(m.velvet.ending=="receipt","The Enforcer can settle the contested pickup")
        g.approach("car")
        t.until(func(): return g.speaker=="car","Return to the released getaway")
    g.choose("car","leave")
    t.expect(m.phase == "safe", "The cell can complete Handover directly from Records")
    g.apply_snapshot(saved)
    g.fire.health["3"] = 0
    g.fire.fallen("3")
    t.expect(m.phase == "open" and m.targets.councillor == g.L.ANCHORS.councillor and m.act("clerk","relay",1), "Losing the Enforcer releases Popovic and the remaining cell can recruit a courier")
    t.reset()
