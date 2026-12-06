extends RefCounted

const Mission = preload("res://records/office_mission.gd")

func has_reply(mission, who, reply, agent = 1) -> bool:
    return mission.choices(who, agent).any(func(item): return item[0] == reply)

func speakers_in_street(t):
    var people = t.g.people
    var shift = people.DATA.data.scout_reads
    var slots = people.speakers.SLOTS
    var initial_time = people.update_clock
    var original = {}
    var peak = {"waitress":0., "driver":0.}
    var grounded = true
    t.expect(people.walkers.size() == 64 and people.batches.size() == 8, "Both voices use the existing ground crowd and wardrobe draws")
    for role in slots:
        var w = people.walkers[slots[role]]
        original[role] = w.duplicate(true)
        var person = w.person
        t.expect(person.id == shift[role].partner and people.walkers.filter(func(other): return other.person.id == person.id).size() == 1, "One live shift resident speaks to " + role)
        if role == "waitress":
            t.expect(person.name == "Milena Rask" and people.nav.rooms.in_cafe(w.at), "Milena speaks from inside the café")
        else:
            t.expect(person.job == "clerk" and person.id != people.DATA.data.cast.clerk.id, "Another Records clerk visits the pickup without moving the dispatch contact")
        var heading = Vector2(sin(w.facing),cos(w.facing))
        t.expect(heading.dot(w.at.direction_to(t.g.location(role))) > .98 and people.listening_partner(role) != null, "The shift resident faces the " + role + " at work")
        t.expect(Array(w.circuit).all(func(p): return people.nav.clear(p) and not people.nav.route(w.at, p).is_empty()), "Duty and shelter are reachable on foot for " + role)
    people.scatter(people.walkers[slots.waitress].at,.15,6.)
    t.expect(people.listening_partner("waitress") == null and people.listening_partner("driver") != null, "A disturbance at the café leaves the pickup conversation alone")
    people.scatter(people.walkers[slots.driver].at,.15,6.)
    t.expect(people.listening_partner("driver") == null, "The clerk stops speaking as soon as the pickup is disturbed")
    for tick in 360:
        people.update_clock += people.STEP
        for role in slots:
            var w = people.walkers[slots[role]]
            people.step_walker(w, slots[role], people.update_clock)
            peak[role] = maxf(peak[role],w.at.distance_to(t.g.location(role)))
            grounded = grounded and people.nav.clear(w.at) and people.nav.levels.walk.fixtures.open_span(w.prev,w.at)
    t.expect(grounded, "Both speakers stay on the walkable pavement while moving to and from shelter")
    for role in slots:
        t.expect(peak[role] > 3. and people.listening_partner(role) != null, "The speaker leaves, then returns within earshot of the " + role)
        people.walkers[slots[role]] = original[role]
        people.pavement.set_foot(slots[role], original[role].at)
    people.update_clock = initial_time
    var stand = t.g.location("cabinet")
    var fixer = people.nodes["1"]
    var original_position = fixer.position
    fixer.position = people.place(stand + Vector2(.26,-.12))
    t.expect(people.free_destination("2",stand,0) == stand, "An idle operative beside a cabinet cannot displace the Tech's work point")
    fixer.position = original_position

func run(t):
    speakers_in_street(t)
    var lead = Mission.new()
    t.expect(lead.lead_range("watch", 0) == 30 and lead.lead_range("watch", 3) == 3 and lead.lead_range("listen", 0) == 5, "Scout study and city use the Unity verb ranges")
    t.expect(lead.connect_roles("waitress", "guard", "lover") and not lead.connect_roles("waitress", "guard", "workmate"), "The opening depends on the cast's actual lover edge")
    t.expect(not has_reply(lead, "waitress", "pressure") and not lead.can_read_lead("guard","listen",1), "A uniform offers a Watch and no invented conversation")
    for agent in 4:
        t.expect(lead.can_read_lead("waitress","listen",agent) and lead.lead_range("listen",agent) == 5, "Every operative can hear an exchange on the street")
    t.expect(lead.read_lead("waitress", "watch", 2) and not has_reply(lead, "waitress", "pressure"), "The routine is public but says nothing about the affair")
    t.expect(lead.read_lead("waitress", "listen", 0) and lead.read_lead("driver", "listen", 0), "Each capstone route has its own hearable lead")
    var entries = lead.history.size()
    t.expect(not lead.read_lead("waitress", "listen", 0) and lead.history.size() == entries, "A repeated Listen never duplicates evidence")
    t.expect(lead.met.is_empty() and lead.known.is_empty() and lead.heard_from.is_empty(), "Overhearing never tells a citizen who the cell is")
    t.expect(lead.lead_lines("waitress").any(func(line): return line.contains("he'll lose his post")) and lead.lead_lines("driver").any(func(line): return line.contains("whoever pays")), "Inez and Lukac each speak their sourced stakes")
    t.expect(lead.lead_lines("waitress").any(func(line): return line.contains("You've just told me his name yourself")) and lead.lead_lines("driver").any(func(line): return line.begins_with("Clerk")), "Inez gives away Arthur's name herself and the driver’s confidant stays anonymous")

    var saved = JSON.parse_string(JSON.stringify(lead.state()))
    var driver = Mission.new()
    t.expect(not has_reply(driver, "driver", "driver_help"), "Garage offer requires hearing why the driver needs cash")
    driver.restore(saved)
    t.expect(not driver.act("driver", "driver_help", 0) and driver.act("driver", "driver_help", 1), "The listening Scout learns what the Fixer can offer")
    driver.arrived("councillor")
    driver.act("councillor", "escort", 3)
    driver.act("car", "leave", 3)
    var receipt = Mission.new()
    receipt.restore(JSON.parse_string(JSON.stringify(driver.state())))
    t.expect(saved.heard_from.is_empty() and saved.known.is_empty(), "Playing a restored route leaves its saved contacts and sources intact")
    t.expect(receipt.driver_helped and receipt.balance == 2 and not receipt.carbon_filed and receipt.known.has("driver"), "The garage receipt and actual eyewitness survive the saved pickup without a named fare")
    t.expect(not receipt.L.Services.words("exchange_press", receipt).contains("inquiry"), "Without a dispatch carbon the unscheduled pickup does not make the paper")
    var fare = Mission.new()
    fare.act("driver", "direct", 1)
    fare.arrived("councillor")
    fare.act("councillor", "escort", 3)
    fare.act("car", "leave", 3)
    t.expect(fare.balance == 1 and fare.carbon_filed and fare.L.Services.words("exchange_press", fare).contains("inquiry"), "Direct fare deducts two dollars and a pickup inquiry appears in the newspaper")
    var helped = Mission.new()
    helped.restore(saved)
    t.expect(helped.scout_evidence == lead.scout_evidence and has_reply(helped, "waitress", "pressure"), "Saved evidence restores the appropriate Fixer choices")
    t.expect(helped.act("waitress", "front", 1) and helped.balance == 2 and helped.front_method == "help", "Learning the need pays Inez's debt for one dollar")
    helped.arrived("guard")
    helped.advance(5.1)
    t.expect(not helped.targets.has("guard") and helped.public_admission(), "Arthur stays with Inez when she was helped")
    t.expect(helped.heard_from.get("guard") == "waitress" and not helped.heard_from.has("councillor") and not helped.known.has("guard"), "Arthur only knows that Inez called him")
    helped.advance(55.)
    helped.arrived("guard")
    helped.arrived("councillor")
    t.expect(helped.phase == "meet" and has_reply(helped, "councillor", "escort"), "Helping preserves the introduction after Arthur returns")

    var pressured = Mission.new()
    pressured.restore(saved)
    t.expect(not pressured.act("waitress","pressure",0) and pressured.act("waitress","pressure",1) and pressured.balance == 3, "Only the Fixer can spend a confidence")
    pressured.arrived("guard")
    pressured.arrived("councillor")
    pressured.advance(4.)
    var ready = Mission.new()
    ready.restore(JSON.parse_string(JSON.stringify(pressured.state())))
    t.expect(ready.act("councillor","escort",3), "An operative at the door can use the short public opening")
    ready.advance(1.1)
    ready.arrived("guard")
    t.expect(ready.phase == "escort" and ready.heard_from.get("councillor") == "cell", "Taking the meeting in time survives Arthur's return")
    pressured.advance(1.1)
    t.expect(pressured.targets.has("guard"), "A warning sends Arthur back after five seconds")
    pressured.arrived("guard")
    t.expect(pressured.phase == "open" and pressured.front_refused and not has_reply(pressured,"waitress","front"), "Arthur's return closes the pressured introduction")
    t.expect(not pressured.public_admission() and has_reply(pressured, "driver", "direct") and has_reply(pressured, "clerk", "relay"), "Arthur closes his wicket and both pickup paths survive the missed meeting")
    pressured.advance(Mission.SHIFT + 100.)
    t.expect(pressured.act("driver","direct",1) and pressured.route == "driver", "The shift clock cannot expire the alternate pickup")

    var older = Mission.new().state()
    for field in ["scout_evidence", "front_method", "front_refused", "guard_leaves_at"]: older.erase(field)
    older.phase = "relay"
    older.route = "front"
    older.leg = 1
    older.heard_from = {"guard":"waitress"}
    older.targets.guard = [0.,-1.]
    var restored = Mission.new()
    restored.restore(older)
    restored.arrived("guard")
    t.expect(restored.targets.has("councillor") and restored.scout_evidence.is_empty(), "An in-progress earlier save keeps its introduction without fabricated discoveries")

    var edited = Mission.new()
    edited.visits = edited.visits.duplicate(true)
    edited.visits.pressure = {"relationship":"workmate", "stay_seconds":8.5, "on_return":"admit"}
    edited.read_lead("waitress","listen",1)
    t.expect(not edited.act("waitress","pressure",1), "An authored relationship must exist between the two actual people")
    edited.visits.pressure.relationship = "lover"
    edited.act("waitress","pressure",1)
    var pinned = Mission.new()
    pinned.restore(JSON.parse_string(JSON.stringify(edited.state())))
    pinned.arrived("guard")
    pinned.advance(8.)
    t.expect(not pinned.targets.has("guard"), "A visit already agreed keeps its authored duration across a save and rule change")
    pinned.advance(.5)
    pinned.arrived("guard")
    pinned.arrived("councillor")
    t.expect(pinned.phase == "meet" and pinned.public_admission() and not pinned.front_refused, "The authored return outcome controls the meeting independently of the approach's name")
