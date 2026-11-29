extends RefCounted

# Runs in a real scene via -- --office-test. Drives the same approach, dialogue,
# movement, meeting and pickup functions as a player. The three runs have fresh state.
var errors = []
var g
func expect(ok, description):
    if not ok: errors.append(description)

func until(check, label):
    for i in 2000:
        if check.call(): return true
        g.advance(.1)
    errors.append(label)
    return false

func talk(who,verb):
    g.approach(who)
    if not until(func(): return g.speaker == who,"Cannot reach "+who): return false
    if not g.mission.choices(who).any(func(c): return c[0] == verb):
        errors.append("Missing choice "+who+" "+verb)
        return false
    g.choose(who,verb)
    return true

func reset():
    g.mission = g.Mission.new()
    g.last_goals.clear()
    g.nav.open_motor_gate(false)
    g.nav.open_reading_room(false)
    g.cancel_talk()
    g.active = 1
    g.all_selected = false
    for key in g.people.nodes:
        var at = g.L.START[int(key)] if key.is_valid_int() else g.L.ANCHORS[key]
        g.people.nodes[key].position = g.people.place(at)
        g.people.paths[key] = PackedVector2Array()
        g.people.aims.erase(key)

func run(city):
    g = city
    reset()
    var legacy = g.snapshot()
    legacy.erase("layout")
    legacy.actors.porter = [9.6,-12.2]
    legacy.actors.clerk = [-10.1,-8.7]
    legacy.actors["1"] = [8.9,-14.4]
    expect(g.apply_snapshot(legacy) and g.location("porter").is_equal_approx(g.L.ANCHORS.porter),"Previous motor-pool save")
    expect(g.location("clerk").is_equal_approx(g.L.ANCHORS.clerk) and g.nav.clear(g.location("1")),"Previous dispatch and squad positions")
    expect(not g.nav.route(g.L.START[0],Vector2(-6,-28)).is_empty(),"Rear service walk")
    expect(g.L.floor_height(g.L.ANCHORS.guard) > .5,"Guard stands on the entrance landing")
    for lane in ["front","relay","direct"]:
        reset()
        if lane == "relay":
            for i in 1100: g.advance(.1)
            expect(g.mission.shift_passed and g.mission.phase == "open","Missed shift should stay playable")
            expect(talk("waitress","tray") and talk("clerk","return"),"Dispatch errand")
        var contact = {"front":"waitress","relay":"clerk","direct":"driver"}[lane]
        if not talk(contact,lane): break
        until(func(): return g.mission.leg >= 1 or g.mission.phase=="meet","No handoff")
        var saved = JSON.parse_string(JSON.stringify(g.snapshot()))
        var before = g.mission.phase
        reset()
        expect(g.apply_snapshot(saved) and g.mission.phase == before,"Mid-route restore")
        if not until(func(): return g.mission.phase=="meet","No meeting on "+lane): break
        if lane == "relay":
            expect(g.mission.heard_from.get("driver")=="porter" and "driver" not in g.mission.known,"Indirect attribution")
        if lane == "front":
            expect(g.mission.heard_from.get("guard")=="waitress" and g.nav.reading_open,"Inez's call and entry")
            expect(g.L.READING_ROOM.has_point(g.location("councillor")),"Indoor appointment")
        if not talk("councillor","escort"): break
        g.approach("car")
        until(func(): return g.speaker=="car","Car inaccessible")
        until(func(): return g.location("councillor").distance_to(g.L.ANCHORS.car)<2.55,"Escort did not arrive")
        g.choose("car","leave")
        expect(g.mission.phase=="safe","Missing live extraction via "+lane)
        expect(talk("waitress","tray") and talk("clerk","return"),"Post-handover exploration and income")
        if lane == "direct":
            expect(talk("clerk","correct") and g.mission.docket_corrected,"Courtesy correction after direct pickup")
        if lane == "relay":
            expect(g.nav.clear(Vector2(12,-5.65)),"The motor court shortcut did not open")
        print("OFFICE ",lane," ",g.mission.phase," at ",int(g.mission.clock),"s · known to ",g.mission.known)
    var clear = g.move_to(Vector2(-6,5))
    expect(clear and g.move_to(Vector2(0,-8)) and not g.move_to(Vector2(6,-12)),"Street, reading room and blocked wing")
    print("OFFICE TEST ", "PASS" if errors.is_empty() else str(errors))
    g.get_tree().quit(0 if errors.is_empty() else 1)
