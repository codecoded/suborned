extends RefCounted

const DATA = preload("res://records/civic_shift.json")
const VISITS = preload("res://records/handover_visits.json")
const L = preload("res://records/office_layout.gd")
const SHIFT = 95.0
var clock = 0.0
var phase = "open"
var route = ""
var leg = 0
var balance = 3
var tray = false
var returned = 0
var shift_passed = false
var known = []
var met = []
var unread = []
var index_consulted=false
const INDEX_CARD = "District index · Councillor Popovic holds the original. Arthur handles appointments at Records Square."
var statements = {}
var heard_from = {}
var scout_evidence = {}
var sightings = {}
var front_method = ""
var visits = VISITS.data
var visit_terms = {}
var front_refused = false
var post_staffed = true
var councillor_at_records = true
var guard_leaves_at = -1.
var crossing = preload("res://records/crossing_request.gd").new()
var velvet = preload("res://records/combat/velvet_set.gd").new()
var note = ""
var history = []
var targets = {}
var escort = 1
var carbon_filed = false
var driver_helped = false
var docket_corrected = false
var held = {}
var entrance_lamps_on = true
var service_patrol = false
var recorded_at = []
const PANELS = {"cabinet":"Records control cabinet","bay_panel":"Loading bay control","square_panel":"Fountain Square watch post"}

func civil_minute() -> int:
    return 17*60+24+floori(clock/12.)

func name_of(id):
    if id in velvet.NAMES: return velvet.NAMES[id]
    if id in L.Services.SITES: return L.Services.title(id)
    if id in PANELS: return PANELS[id]
    if id == "car": return "Getaway car"
    return DATA.data.cast[id].name

func remember(text):
    note = text
    history.push_front(text)
    if history.size() > 12:
        history.pop_back()

func handover_discovered() -> bool:
    return phase != "open" or not known.is_empty() or "guard" in met or "driver" in met or "clerk" in met or "councillor" in met or scout_evidence.get("driver", {}).has("watch")

func goal():
    if phase=="escort" and velvet.blocked(): return velvet.report()
    if phase == "safe" and carbon_filed and not docket_corrected:
        return "Popovic is safe. Your pickup is on file at dispatch."
    if phase == "safe":
        return "Popovic is safe. The evening shift is yours."
    if phase == "escort":
        return "Walk Popovic to the cell’s car at Fountain Quay."
    if phase == "meet":
        if route != "front": return "Meet Popovic in the service bay."
        return "Meet Popovic in the reading room before Arthur gets back." if visit_terms.get("on_return") == "withdraw" else "Meet Popovic in the public reading room."
    if phase == "relay":
        if route == "front": return "Follow the call from the café."
        return "Meet the official pickup at the service bay." if leg >= 2 else "Follow the blue dispatch docket."
    if front_refused: return "Arthur is back on duty. Dispatch and Popovic’s driver still take pickup requests."
    if handover_discovered(): return "Popovic has the original at Records. Reach him at the office or arrange a pickup."
    if scout_evidence.get("waitress", {}).has("listen"): return "Inez knows the Records guard. Speak to her when you’re ready."
    return "Explore Harbour. The café terrace overlooks Civic Records."

func discover(id):
    if id not in met:
        met.append(id)
        mark_changed(id)

func record_words(id, words):
    if id in met and statements.get(id, "") != words:
        statements[id] = words
        mark_changed(id)

func record_sighting(id, at):
    if id not in DATA.data.scout_reads: return
    var first = not has_file(id)
    sightings[id] = [at.x, at.y, at.z]
    if first: mark_changed(id)

func consult_index():
    if index_consulted: return false
    index_consulted=true
    mark_changed("councillor")
    remember(INDEX_CARD)
    return true

func has_file(id):
    return id in met or sightings.has(id) or scout_evidence.has(id) or (id=="councillor" and index_consulted)

func file_ids():
    var ids = met.duplicate()
    for id in L.CAST:
        if has_file(id) and id not in ids: ids.append(id)
    return ids

func mark_changed(id):
    if has_file(id) and id not in unread: unread.append(id)

func heard_request(recipient, source):
    heard_from[recipient] = source
    mark_changed(recipient)
    mark_changed(source)

func lead_range(verb, agent) -> float:
    if agent < 0 or agent >= L.CREW.size(): return 0.
    if verb == "watch": return DATA.data.watch_reach[agent]
    if verb == "listen": return DATA.data.listen_reach
    return 0.

func can_read_lead(role, verb, agent) -> bool:
    if role in velvet.POSTS: return verb=="watch" and lead_range(verb,agent)>0. and velvet.can_watch(role)
    return lead_range(verb, agent) > 0. and DATA.data.scout_reads.get(role, {}).has(verb) and role not in heard_from and not scout_evidence.get(role, {}).has(verb)

func lead_lines(role) -> Array:
    var lines = []
    for beat in DATA.data.scout_reads.get(role, {}).get("exchange", []):
        var speaker = {"milena":"Milena", "clerk":"Clerk"}.get(beat.speaker)
        if not speaker: speaker = name_of(beat.speaker).get_slice(" ", 0)
        lines.append("%s   “%s”" % [speaker, beat.line])
    return lines

func read_lead(role, verb, agent) -> bool:
    if not can_read_lead(role, verb, agent): return false
    if role in velvet.POSTS: return velvet.identify(self)
    if not scout_evidence.has(role): scout_evidence[role] = {}
    var fact = DATA.data.scout_reads[role][verb]
    scout_evidence[role][verb] = fact
    mark_changed(role)
    remember("%s · %s" % [L.CREW[agent], fact])
    return true

func staff_invitation() -> bool:
    return heard_from.get("guard") == "waitress" and (visit_terms.get("on_return") == "admit" or front_method == "legacy")

func public_admission() -> bool:
    var invitation = staff_invitation()
    return not post_staffed or invitation or phase == "safe"

func pickup_available() -> bool:
    return phase == "open" or (route == "front" and phase in ["relay", "meet"])

func can_call_arthur(method) -> bool:
    return connect_roles("waitress", "guard", visits[method].relationship)

func connect_roles(a, b, kind = ""):
    var left = DATA.data.cast[a]
    var right = DATA.data.cast[b]
    for edge in DATA.data.ties:
        if kind != "" and edge.kind != kind: continue
        if (edge.a == left.id and edge.b == right.id) or (edge.mutual and edge.b == left.id and edge.a == right.id):
            return true
    return false

func choices(id, agent = 1):
    if id in L.Services.SITES:
        return [["soda","Turn the coin slide · $1"]] if L.Services.SITES[id][0]=="Sunpop" and balance>0 else []
    var options = velvet.choices(self,id,agent)
    if id in PANELS:
        options.append(["restore","Resume the live picture."] if held.get(id,false) else ["hold","Hold the picture on this circuit."])
        if id == "cabinet":
            options.append(["lamps_off","Switch off the Records entrance lamps."] if entrance_lamps_on else ["lamps_on","Switch on the Records entrance lamps."])
            options.append(["work_order","Return the patrol to its rounds." if service_patrol else "Send the patrol to the dispatch siding."])
        return options
    match id:
        "waitress":
            if phase == "open" and front_method == "" and not front_refused:
                var informed = scout_evidence.get("waitress", {}).has("listen")
                if informed and balance >= 1 and can_call_arthur("help"): options.append(["front","Clear her Bureau loan · $1"])
                elif not informed and balance >= 2 and can_call_arthur("pay"): options.append(["front","Pay her to call the door guard · $2"])
                if informed and agent == 1 and can_call_arthur("pressure"): options.append(["pressure","Threaten to tell Records about Arthur · $0"])
            if not tray:
                options.append(["tray","Take the empty lunch tray back to dispatch."])
        "driver":
            if pickup_available() and connect_roles("driver", "councillor", "workmate"):
                if agent == 1 and balance >= 1 and scout_evidence.get("driver", {}).has("listen"):
                    options.append(["driver_help","Cover his garage bill · $1 · no name on the booking"])
                if balance >= 2: options.append(["direct","Pay $2 for a private pickup. Your name goes on the carbon."])
        "clerk":
            if tray:
                options.append(["return","Return Inez’s tray. Collect $1."])
            if pickup_available() and connect_roles("clerk","porter","workmate") and connect_roles("driver","councillor","workmate"):
                options.append(["relay","Ask the clerk to send a pickup docket through a workmate."])
            if phase == "safe" and carbon_filed and not docket_corrected and (returned>0 or velvet.standing>0):
                options.append(["correct","Ask for a courtesy correction to the pickup book."])
        "councillor":
            if phase == "meet":
                options.append(["escort","Show him the file reference. Offer a ride out."])
            if agent == 3 and councillor_at_records and not post_staffed and pickup_available():
                options.append(["take","Take Popovic and the original into custody."])
        "car":
            if phase == "escort" and not velvet.blocked() and (route != "office" or agent == 3):
                options.append(["leave","Open the rear door for Popovic."])
    return options

func words(id):
    if id in velvet.POSTS: return velvet.words(id)
    if id=="car" and velvet.blocked(): return "The wheelman has your exit. His captain holds out a receipt. He wants your signature or the original."
    if id in L.Services.SITES: return L.Services.words(id,self)
    if id == "cabinet":
        return "Orbit Walk · Records circuit 04. " + ("The camera is holding a still. " if held.get(id,false) else "The camera is live. ") + ("The entrance lamps are on." if entrance_lamps_on else "The entrance lamps are off.")
    if id in PANELS:
        return "The console is holding a still frame. The operator can restore the live picture here." if held.get(id,false) else "A green pilot shows the operator has a live picture. These switches are marked for a cell technician."
    match id:
        "waitress":
            if front_method == "pressure":
                return "I told Arthur what you said. Whatever happens, he was only looking out for me." if heard_from.has("guard") else "I called him. You leave him out of this."
            if front_method == "help": return "For once I can face tomorrow’s post. He knows my ring. He’ll come for me."
            if route == "front": return "He knows my ring. Give him a moment to cross the square."
            if scout_evidence.get("waitress", {}).has("listen"): return "Arthur could lose his post over this. Whatever you came to ask, leave his name out of it."
            return "I can see the Records door from here. If you want to speak to the man on duty, I can ring him."
        "guard":
            if visit_terms.get("on_return") == "withdraw" and heard_from.has("guard"):
                return "The reading room is closed. You can ask at dispatch." if front_refused else "Something’s wrong. I’m going back to my post."
            if route == "front" and heard_from.has("guard"): return "It was a personal call. The rest is between Inez and me."
            return "Popovic signed for the original this morning. If his driver calls, I send him round to the service entrance."
        "clerk":
            if tray: return "There’s our tray. Leave it here, beside the blue copy. Popovic signed for the original this morning."
            if phase == "safe" and carbon_filed and not docket_corrected:
                if velvet.standing>0: return "Word gets around. You got that crew off our quay. Shall I put your fare down as a staff lift?"
                return "Your name’s on the driver’s carbon. Bring back the café tray and I can file a courtesy correction." if returned==0 else "You brought our tray back. Shall I put that fare down as a staff lift?"
            if docket_corrected: return "Staff lift. That’s what the book says now. The driver will still remember you."
            return "Councillor Popovic signed for the original. I keep the blue copy. My workmate at the loading doors can put it in his driver’s hand."
        "porter":
            if heard_from.has("porter"): return "A docket from " + name_of("clerk").get_slice(" ",0) + ". I signed for it. He’ll get his car."
            return "Blue copies go round the back. Even after the public counter shuts."
        "driver":
            if heard_from.get("driver","") == "porter": return "Dispatch wants a stop at the side entrance. Nobody told me who the passenger is meeting."
            if driver_helped: return "That’ll see me to payday, and the garage off my back. Don’t tell me who’s waiting in that yard."
            if scout_evidence.get("driver", {}).has("listen"): return "Popovic keeps the file with him. Get the garage off my back and I can pick him up at the bay."
            return "I drive Councillor Popovic. He keeps the file with him at Records. I call up when his car is wanted."
        "councillor":
            if phase == "meet": return "Those are your faces in this folder. Security made a second request. If I come with you, the original comes too."
            if phase == "escort" and route == "office": return "I have the original. All right. I’m coming."
            if phase == "escort": return "Keep the car where I can see it. I’m bringing the original."
            if phase == "safe": return "The film is in the folder. We can talk here."
            return "The original is here with me. Security asked for it. If you want to see it, speak to the registry."
        "car": return "The rear seat is clear. The engine is running."
    return ""

func act(id, choice, agent):
    if velvet.act(self,id,choice,agent): return true
    if not choices(id, agent).any(func(c): return c[0] == choice):
        return false
    match choice:
        "soda":
            balance-=1
            remember(L.CREW[agent]+" collected a cold bottle of Sunpop.")
        "hold","restore":
            if agent != 2: return false
            held[id] = choice == "hold"
            remember(name_of(id) + (" is holding the picture." if held[id] else " is showing a live picture."))
        "lamps_off","lamps_on":
            if agent != 2: return false
            entrance_lamps_on = choice == "lamps_on"
            remember("The lamps over the Records steps came on." if entrance_lamps_on else "The lamps over the Records steps went out.")
        "work_order":
            if agent != 2: return false
            service_patrol = not service_patrol
            remember("Dispatch has called the patrol to the siding." if service_patrol else "The patrol is back on its ordinary round.")
        "tray":
            tray = true
            remember("Inez lent you her lunch tray. Dispatch pays its deposit.")
        "return":
            tray = false
            returned += 1
            balance += 1
            remember("Dispatch returned the café tray’s $1 deposit.")
        "front","pressure":
            if choice == "pressure":
                front_method = "pressure"
            elif scout_evidence.get("waitress", {}).has("listen"):
                front_method = "help"
                balance -= 1
            else:
                front_method = "pay"
                balance -= 2
            visit_terms = visits[front_method].duplicate()
            start_route("front","waitress")
            targets["guard"] = L.ANCHORS.cafe_call
            if front_method == "pressure": remember("Inez rang Arthur. She kept her voice low until the line went quiet.")
            elif front_method == "help": remember("Her Bureau loan is cleared. Inez called Arthur herself.")
            else: remember("Inez took the money and rang Arthur at the Records door.")
        "relay":
            if not connect_roles("clerk","porter","workmate"): return false
            start_route("dispatch","clerk")
            targets["clerk"] = L.ANCHORS.porter + Vector2(.9,0)
            remember("The clerk has stamped a blue copy for the porter at the loading doors.")
        "direct","driver_help":
            driver_helped = choice == "driver_help"
            balance -= 1 if driver_helped else 2
            carbon_filed = not driver_helped
            start_route("driver","driver")
            heard_request("councillor", "driver")
            send_councillor()
            if driver_helped:
                remember("Lukac will bring Popovic to the service bay. The garage holds its receipt. Dispatch has no fare in your name.")
            else:
                remember("The driver wrote down your fare. He can identify your operative.")
        "correct":
            docket_corrected = true
            remember("Dispatch filed the fare as a staff lift. Only the driver remembers the original booking.")
        "take","escort":
            if choice == "take": route = "office"
            phase = "escort"
            escort = agent
            targets.erase("councillor")
            if route in ["office","front"] and not heard_from.has("councillor"): heard_request("councillor", "cell")
            if choice == "take":
                if "councillor" not in known: known.append("councillor")
                remember("Popovic and the original are in the Enforcer’s custody. He has seen the Enforcer’s face.")
            else: remember("Popovic brought the original. He’ll follow " + L.CREW[agent] + " to the car.")
        "leave":
            phase = "safe"
            targets["councillor"] = L.ANCHORS.car
            remember("Popovic is safe in the car. The file is yours. The district carries on.")
    return true

func start_route(kind, who):
    targets.erase("councillor")
    phase = "relay"
    route = kind
    if who not in known: known.append(who)
    heard_request(who, "cell")
    leg = 0

func send_councillor():
    phase = "relay"
    leg = 2
    var bay = L.ANCHORS.reading if route == "front" else L.ANCHORS.side
    targets["councillor"] = bay

func arrived(who):
    if not targets.has(who): return
    var reached = targets[who]
    targets.erase(who)
    if who == "guard" and front_method != "":
        if reached.is_equal_approx(L.ANCHORS.cafe_call):
            post_staffed = false
            heard_request("guard", "waitress")
            if route == "front" and phase == "relay" and leg == 0:
                leg = 1
                targets.councillor = L.ANCHORS.reading
            guard_leaves_at = clock + visit_terms.get("stay_seconds", visits.pay.stay_seconds)
            if visit_terms.get("on_return") == "withdraw":
                remember("Inez warned Arthur that somebody knows about them. The reading room is clear while he is away.")
            else:
                remember("Arthur answered Inez’s call and stayed beside her. His post at the public door is empty.")
        else:
            post_staffed = true
            if visit_terms.get("on_return") == "withdraw":
                front_refused = true
                if route == "front" and phase in ["relay", "meet"]:
                    route = ""
                    leg = 0
                    phase = "open"
                    targets.councillor = L.ANCHORS.councillor
                    remember("Arthur closed the reading-room wicket. Popovic is back at his desk. The motor pool still takes calls.")
            elif front_method == "legacy" and route == "front" and phase == "relay" and leg == 1 and not targets.has("councillor"):
                heard_request("councillor", "guard")
                send_councillor()
        return
    if phase != "relay": return
    if who == "clerk" and route == "dispatch" and leg == 0:
        heard_request("porter", "clerk")
        leg = 1
        targets.porter = L.ANCHORS.driver + Vector2(-1.05,0)
        remember("The porter signed for the docket and is taking it to the driver.")
    elif who == "porter" and route == "dispatch" and leg == 1:
        heard_request("driver", "porter")
        heard_request("councillor", "driver")
        send_councillor()
        remember("The driver has the blue copy. Popovic will meet you at the side bay.")
    elif who == "councillor" and (leg == 2 or (route == "front" and leg == 1)):
        leg = 2
        phase = "meet"
        if route == "front" and visit_terms.get("on_return") == "withdraw": remember("Popovic is at the reading-room counter. Arthur has not returned yet.")
        elif route == "front": remember("Popovic has his file at the reading-room counter. Arthur left his post to see Inez.")
        else: remember("Popovic has his folder at the loading bay. Speak to him when you’re ready.")

func advance(delta):
    clock += delta
    if guard_leaves_at >= 0. and clock >= guard_leaves_at:
        guard_leaves_at = -1.
        targets.guard = L.ANCHORS.public + Vector2(1.1,0)
        remember("Arthur left Inez at the café and is heading back to the Records door.")
    if clock >= SHIFT and not shift_passed:
        shift_passed = true

func escort_down(replacement):
    if route != "office":
        escort = replacement
        return
    phase = "open"
    route = ""
    leg = 0
    targets.councillor = L.ANCHORS.councillor
    remember("The Enforcer went down. Popovic is taking the original back to Records.")

func state():
    var goals = {}
    for id in targets:
        goals[id] = [targets[id].x,targets[id].y]
    return {"incident_version":2,"index_consulted":index_consulted,"phase":phase,"clock":clock,"crossing":crossing.state(),"velvet":velvet.state(),"route":route,"leg":leg,"balance":balance,"tray":tray,"returned":returned,
        "shift_passed":shift_passed,"post_staffed":post_staffed,"known":known.duplicate(),"met":met.duplicate(),"heard_from":heard_from.duplicate(),
        "scout_evidence":scout_evidence.duplicate(true),"sightings":sightings.duplicate(true),"front_method":front_method,"visit_terms":visit_terms.duplicate(),"front_refused":front_refused,"guard_leaves_at":guard_leaves_at,"driver_helped":driver_helped,
        "held":held.duplicate(),"entrance_lamps_on":entrance_lamps_on,"service_patrol":service_patrol,"recorded_at":recorded_at.duplicate(),"history":history.duplicate(),"note":note,"targets":goals,"escort":escort,"carbon_filed":carbon_filed,"docket_corrected":docket_corrected,"unread":unread.duplicate(),"statements":statements.duplicate()}

func restore(s):
    for key in ["phase","clock","route","leg","balance","tray","returned","shift_passed","note","escort"]:
        set(key,s[key])
    for key in ["known","met","heard_from","history"]:
        set(key,s[key].duplicate())
    index_consulted=s.get("index_consulted",false)
    crossing.restore(s.get("crossing",{}))
    velvet.restore(s.get("velvet",{}))
    if phase=="safe" and not s.has("velvet"): velvet.phase="gone"
    if route == "driver" and not heard_from.has("councillor"): heard_from["councillor"] = "driver"
    held = s.get("held",{}).duplicate()
    entrance_lamps_on = s.get("entrance_lamps_on",true)
    service_patrol = s.get("service_patrol",false)
    recorded_at = s.get("recorded_at",[]).duplicate()
    carbon_filed = s.get("carbon_filed",false)
    driver_helped = s.get("driver_helped",false)
    docket_corrected = s.get("docket_corrected",false)
    unread = s.get("unread",[]).duplicate()
    statements = s.get("statements",{}).duplicate()
    front_method = s.get("front_method", "legacy" if route == "front" else "")
    visit_terms = s.get("visit_terms", visits.get(front_method, {})).duplicate()
    front_refused = s.get("front_refused", false)
    post_staffed = s.get("post_staffed", true)
    guard_leaves_at = s.get("guard_leaves_at", -1.)
    sightings.clear()
    var saved_sightings = s.get("sightings", {})
    if saved_sightings is Dictionary:
        for role in DATA.data.scout_reads:
            var at = saved_sightings.get(role)
            if at is Array and at.size() == 3 and at.all(func(v): return (v is float or v is int) and is_finite(v)):
                sightings[role] = at.duplicate()
    scout_evidence.clear()
    for role in DATA.data.scout_reads:
        var saved = s.get("scout_evidence", {}).get(role)
        if saved is Dictionary:
            for verb in ["watch", "listen"]:
                if saved.has(verb) and DATA.data.scout_reads[role].has(verb):
                    if not scout_evidence.has(role): scout_evidence[role] = {}
                    scout_evidence[role][verb] = DATA.data.scout_reads[role][verb]
    targets.clear()
    for id in s.targets:
        targets[id] = Vector2(s.targets[id][0],s.targets[id][1])
