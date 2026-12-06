extends RefCounted

const DATA = preload("res://records/civic_shift.json")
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
var statements = {}
var heard_from = {}
var crossing = preload("res://records/crossing_request.gd").new()
var note = ""
var history = []
var targets = {}
var escort = 1
var carbon_filed = false
var docket_corrected = false
var held = {}
var entrance_lamps_on = true
var service_patrol = false
var recorded_at = []
const PANELS = {"cabinet":"Records control cabinet","bay_panel":"Loading bay control","square_panel":"Fountain Square watch post"}

func civil_minute() -> int:
    return 17*60+24+floori(clock/12.)

func name_of(id):
    if id in L.Services.SITES: return L.Services.title(id)
    if id in PANELS: return PANELS[id]
    if id == "car": return "Getaway car"
    return DATA.data.cast[id].name

func remember(text):
    note = text
    history.push_front(text)
    if history.size() > 12:
        history.pop_back()

func goal():
    if phase == "safe" and carbon_filed and not docket_corrected:
        return "Popovic is safe. Your pickup is on file at dispatch."
    if phase == "safe":
        return "Popovic is safe. The evening shift is yours."
    if phase == "escort":
        return "Walk Popovic to the cell’s car at Fountain Quay."
    if phase == "meet":
        return "Arthur has opened the front door. Meet Popovic in the reading room." if route == "front" else "Meet Popovic in the service bay."
    if phase == "relay":
        return "Follow the call from the café." if route == "front" else "Follow the blue dispatch docket."
    if shift_passed:
        return "The public shift has ended. Dispatch still takes calls."
    return "Bring Popovic and his file to your car. Inez at the café knows his door guard."

func discover(id):
    if id not in met:
        met.append(id)
        mark_changed(id)

func record_words(id, words):
    if id in met and statements.get(id, "") != words:
        statements[id] = words
        mark_changed(id)

func mark_changed(id):
    if id in met and id not in unread: unread.append(id)

func heard_request(recipient, source):
    heard_from[recipient] = source
    mark_changed(recipient)
    mark_changed(source)

func connect_roles(a, b):
    var left = DATA.data.cast[a]
    var right = DATA.data.cast[b]
    for edge in DATA.data.ties:
        if (edge.a == left.id and edge.b == right.id) or (edge.mutual and edge.b == left.id and edge.a == right.id):
            return true
    return left.get("lover","") == b

func choices(id):
    if id in L.Services.SITES:
        return [["soda","Turn the coin slide · $1"]] if L.Services.SITES[id][0]=="Sunpop" and balance>0 else []
    var options = []
    if id in PANELS:
        options.append(["restore","Resume the live picture."] if held.get(id,false) else ["hold","Hold the picture on this circuit."])
        if id == "cabinet":
            options.append(["lamps_off","Switch off the Records entrance lamps."] if entrance_lamps_on else ["lamps_on","Switch on the Records entrance lamps."])
            options.append(["work_order","Return the patrol to its rounds." if service_patrol else "Send the patrol to the dispatch siding."])
        return options
    match id:
        "waitress":
            if phase == "open":
                options.append(["front","Cover her $1 till shortage and ask her to ring Arthur." if balance > 0 else "Carry the café tray to dispatch for her call."])
            if not tray:
                options.append(["tray","Take the empty lunch tray back to dispatch."])
        "driver":
            if phase == "open":
                if balance >= 2: options.append(["direct","Pay $2 for a private pickup. Your name goes on the carbon."])
        "clerk":
            if tray:
                options.append(["return","Return Inez’s tray. Collect $1."])
            if phase == "open":
                options.append(["relay","Ask the clerk to send a pickup docket through a workmate."])
            if phase == "safe" and carbon_filed and not docket_corrected and returned > 0:
                options.append(["correct","Ask for a courtesy correction to the pickup book."])
        "councillor":
            if phase == "meet":
                options.append(["escort","Show him the file reference. Offer a ride out."])
        "car":
            if phase == "escort":
                options.append(["leave","Open the rear door for Popovic."])
    return options

func words(id):
    if id in L.Services.SITES: return L.Services.words(id,self)
    if id == "cabinet":
        return "Orbit Walk · Records circuit 04. " + ("The camera is holding a still. " if held.get(id,false) else "The camera is live. ") + ("The entrance lamps are on." if entrance_lamps_on else "The entrance lamps are off.")
    if id in PANELS:
        return "The console is holding a still frame. The operator can restore the live picture here." if held.get(id,false) else "A green pilot shows the operator has a live picture. These switches are marked for a cell technician."
    match id:
        "waitress":
            if route == "front" and phase != "open": return "Arthur knows my ring. He’ll bring the councillor down himself."
            return "A pound short, and the till counts again tonight. Arthur at the public door usually helps me out."
        "guard":
            if route == "front" and heard_from.has("guard"): return "Inez put her name to the appointment. That’s good enough for me."
            return "Appointments come through the café phone or the dispatch book. Nobody goes in on my word alone."
        "clerk":
            if tray: return "I was wondering where our tray had gone. Leave it on my counter."
            if phase == "safe" and carbon_filed and not docket_corrected:
                return "Your name’s on the driver’s carbon. Bring back the café tray and I can file a courtesy correction." if returned==0 else "You brought our tray back. Shall I put that fare down as a staff lift?"
            if docket_corrected: return "Staff lift. That’s what the book says now. The driver will still remember you."
            return "The councillor’s file has a blue copy. My workmate at the loading doors can put it in the driver’s hand."
        "porter":
            if heard_from.has("porter"): return "A docket from " + name_of("clerk").get_slice(" ",0) + ". I signed for it. He’ll get his car."
            return "Blue copies go round the back. Even after the public counter shuts."
        "driver":
            if heard_from.get("driver","") == "porter": return "Dispatch wants a stop at the side entrance. Nobody told me who the passenger is meeting."
            return "The public shift ends. My car stays on the books. Tell me yourself, or send down the blue copy."
        "councillor":
            if phase == "meet": return "Those are your faces in this folder. Security made a second request. If I come with you, the original comes too."
            if phase == "escort": return "Keep the car where I can see it. I’m bringing the original."
            if phase == "safe": return "The film is in the folder. We can talk here."
            return "File enquiries go through the registry. I have another appointment."
        "car": return "The rear seat is clear. The engine is running."
    return ""

func act(id, choice, agent):
    if not choices(id).any(func(c): return c[0] == choice):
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
            remember("Tray returned. Inez’s till balances and dispatch paid you $1.")
        "front":
            if balance <= 0 and returned == 0:
                tray = true
                remember("Bring Inez’s tray to dispatch. Its deposit covers the shortage.")
                return true
            if balance > 0: balance -= 1
            if not connect_roles("waitress","guard"): return false
            start_route("front","waitress")
            targets["guard"] = L.ANCHORS.cafe_call
            remember("Inez rang Arthur. He’s crossing the square to take her message.")
        "relay":
            if not connect_roles("clerk","porter"): return false
            start_route("dispatch","clerk")
            targets["clerk"] = L.ANCHORS.porter + Vector2(.9,0)
            remember("The clerk has stamped a blue copy for the porter at the loading doors.")
        "direct":
            balance -= 2
            carbon_filed = true
            start_route("driver","driver")
            heard_request("councillor", "driver")
            send_councillor()
            remember("The driver wrote down your fare. He can identify your operative.")
        "correct":
            docket_corrected = true
            remember("Dispatch filed the fare as a staff lift. Only the driver remembers the original booking.")
        "escort":
            phase = "escort"
            escort = agent
            targets.erase("councillor")
            remember("Popovic brought the original. He’ll follow " + L.CREW[agent] + " to the car.")
        "leave":
            phase = "safe"
            targets["councillor"] = L.ANCHORS.car
            remember("Popovic is safe in the car. The file is yours. The district carries on.")
    return true

func start_route(kind, who):
    phase = "relay"
    route = kind
    known.append(who)
    heard_request(who, "cell")
    leg = 0

func send_councillor():
    phase = "relay"
    leg = 2
    var bay = L.ANCHORS.reading if route == "front" else L.ANCHORS.side
    targets["councillor"] = bay

func arrived(who):
    if not targets.has(who): return
    targets.erase(who)
    if phase != "relay": return
    if who == "guard" and route == "front" and leg == 0:
        heard_request("guard", "waitress")
        leg = 1
        targets.guard = L.ANCHORS.public + Vector2(1.1,0)
        remember("Arthur heard it from Inez. He’s opening the public door.")
    elif who == "guard" and route == "front" and leg == 1:
        heard_request("councillor", "guard")
        send_councillor()
    elif who == "clerk" and route == "dispatch" and leg == 0:
        heard_request("porter", "clerk")
        leg = 1
        targets.porter = L.ANCHORS.driver + Vector2(-1.05,0)
        remember("The porter signed for the docket and is taking it to the driver.")
    elif who == "porter" and route == "dispatch" and leg == 1:
        heard_request("driver", "porter")
        heard_request("councillor", "driver")
        send_councillor()
        remember("The driver has the blue copy. Popovic will meet you at the side bay.")
    elif who == "councillor" and leg == 2:
        phase = "meet"
        remember("Popovic has his file at the reading-room counter. Arthur has opened the front door." if route == "front" else "Popovic has his folder at the loading bay. Speak to him when you’re ready.")

func advance(delta):
    clock += delta
    if clock >= SHIFT and not shift_passed:
        shift_passed = true
        if phase == "open":
            targets.councillor = L.ANCHORS.late
            remember("The office chime sounds. Popovic has taken his file to dispatch. Both contacts can still reach him.")

func state():
    var goals = {}
    for id in targets:
        goals[id] = [targets[id].x,targets[id].y]
    return {"phase":phase,"clock":clock,"crossing":crossing.state(),"route":route,"leg":leg,"balance":balance,"tray":tray,"returned":returned,
        "shift_passed":shift_passed,"known":known.duplicate(),"met":met.duplicate(),"heard_from":heard_from.duplicate(),
        "held":held.duplicate(),"entrance_lamps_on":entrance_lamps_on,"service_patrol":service_patrol,"recorded_at":recorded_at.duplicate(),"history":history.duplicate(),"note":note,"targets":goals,"escort":escort,"carbon_filed":carbon_filed,"docket_corrected":docket_corrected,"unread":unread.duplicate(),"statements":statements.duplicate()}

func restore(s):
    for key in ["phase","clock","route","leg","balance","tray","returned","shift_passed","known","met","heard_from","history","note","escort"]:
        set(key,s[key])
    crossing.restore(s.get("crossing",{}))
    if route == "driver" and not heard_from.has("councillor"): heard_from["councillor"] = "driver"
    held = s.get("held",{}).duplicate()
    entrance_lamps_on = s.get("entrance_lamps_on",true)
    service_patrol = s.get("service_patrol",false)
    recorded_at = s.get("recorded_at",[]).duplicate()
    carbon_filed = s.get("carbon_filed",false)
    docket_corrected = s.get("docket_corrected",false)
    unread = s.get("unread",[]).duplicate()
    statements = s.get("statements",{}).duplicate()
    targets.clear()
    for id in s.targets:
        targets[id] = Vector2(s.targets[id][0],s.targets[id][1])
