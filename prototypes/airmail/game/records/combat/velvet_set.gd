extends RefCounted

# One wheelman stays in the sedan. The two street contacts can be met before
# anyone books a pickup. The other two only step onto the street at the kerb.
const POSTS = {"quay_lookout":Vector2(-52.,-7.), "bay_lookout":Vector2(9.25,-18.),
    "quay_captain":Vector2(-50.6,.9), "quay_wing":Vector2(-47.4,-2.1)}
const NAMES = {"quay_lookout":"Velvet Set lookout", "bay_lookout":"Velvet Set runner",
    "quay_captain":"Velvet Set captain", "quay_wing":"Velvet Set escort"}
const PASSENGERS = ["quay_captain","quay_wing"]
const STATES = ["watching","inbound","posted","fight","leaving","gone"]
const REASONS = ["","dispatch","fare","sighting","gunfire"]
const ENDS = ["","diverted","receipt","broken","escaped"]
const SIGNAL = "The runner takes bookings on the loading doors’ private line. A change from the porter will send the sedan to the empty siding."
var phase = "watching"
var reason = ""
var ending = ""
var identified = false
var spotted = false
var bought_off = false
var relay = ""
var challenged = false
var deployed = false
var called_guard = false
var guard_threatened = false
var cell_fired = false
var heard = false
var standing = 0
var distance = 0.
var withdrawn = []

func active():
    return phase not in ["leaving","gone"]

func blocked():
    return deployed and phase in ["posted","fight"]

func can_watch(id):
    return id in POSTS and active() and id not in withdrawn and not identified

func spot(m):
    if spotted or not active(): return false
    spotted=true
    m.remember("Violet sleeves at Fountain Quay. Watch their hand signal or speak to the runner at the loading bay.")
    return true

func identify(m):
    if identified or not active(): return false
    identified = true
    spotted = true
    m.remember("Velvet Set signal filed. "+SIGNAL)
    return true

func call_car(m,source):
    if phase!="watching": return
    reason=source
    phase="inbound"
    var tip={"fare":"The driver’s carbon named Fountain Quay.", "dispatch":"The runner saw the blue docket change hands.",
        "sighting":"The lookout recognised Popovic outside Records.", "gunfire":"The lookout called in the shots."}
    m.remember(tip[source]+" A Velvet Set sedan is pulling up at the quay.")

func challenge(m):
    if challenged or phase!="posted": return
    challenged=true
    m.remember("Two taps on the roof. The captain wants a signature for Popovic. The cell can answer at the car or send word through dispatch.")

func fight(m):
    if not active() or phase=="fight": return
    if phase=="watching": call_car(m,"gunfire")
    phase="fight"
    m.remember("The Velvet Set have drawn. Get Popovic clear, or drive them off.")

func finish(m,outcome):
    if not active(): return
    ending=outcome
    phase="leaving"
    relay=""
    if outcome=="broken" and cell_fired and heard: standing=1
    var endings={"diverted":"The wheelman got the porter’s change of pickup. The Velvet Set are off to the empty siding.",
        "receipt":"The captain pocketed the signed receipt. The original stays with Popovic. Trail +1.",
        "broken":"The Velvet Set broke. The wheelman is calling his people back.",
        "escaped":"Popovic got into the car before the Velvet Set could stop him."}
    m.remember(endings[outcome]+(" Fountain Quay saw you drive them off. Standing +1." if standing>0 else ""))

func choices(m,id,agent):
    var actions=[]
    if not active(): return actions
    if id=="quay_lookout" and agent==1 and not bought_off and identified and phase!="fight" and m.balance>=1:
        actions.append(["buy_lookout","Buy his silence · $1"])
    if id=="clerk" and relay=="" and (identified or challenged) and m.connect_roles("clerk","porter","workmate"):
        actions.append(["divert_sedan","Have the porter change the pickup · free"])
    if id in ["car","quay_captain"] and blocked() and m.phase=="escort":
        if phase=="posted":
            actions.append(["call_bluff","Refuse the captain · starts a fight"])
        actions.append(["sign_receipt","Sign for Popovic · +1 Trail"])
    return actions

func act(m,id,verb,agent):
    if not choices(m,id,agent).any(func(choice): return choice[0]==verb): return false
    match verb:
        "buy_lookout":
            bought_off=true
            m.balance-=1
            m.remember("The lookout took the dollar. He’ll walk away and keep Popovic off the wire.")
        "divert_sedan":
            relay="requested"
            m.mark_changed("clerk")
            m.remember("The clerk rang her workmate. The porter will send the change from the loading doors.")
        "call_bluff": fight(m)
        "sign_receipt": finish(m,"receipt")
    return true

func report():
    if ending!="":
        return {"diverted":"The porter sent the crew to an empty siding. Only the clerk heard your request.",
            "receipt":"The captain has a receipt bearing the cell’s signature. Trail +1.",
            "escaped":"The crew missed Popovic at the quay.", "broken":"The Velvet Set abandoned the quay."}[ending]+(" District Standing +1." if standing else "")
    if relay!="": return "The clerk passed the change of pickup to the porter. Follow him to the dispatch phone."
    if blocked(): return "The sedan holds the quay. Speak at the car, send a false pickup through dispatch, or drive the crew off."
    if phase=="fight": return "The Velvet Set have drawn. Their wheelman is still at the quay."
    if reason!="": return "The wheelman is bringing the crew to Fountain Quay."
    if bought_off: return "The lookout has walked away. A booking on paper can still bring the crew."
    if identified: return SIGNAL
    return "Watch the lookout by Meridian Tickets, or speak to the runner at the loading bay." if spotted else ""

func words(id):
    match id:
        "quay_lookout":
            if bought_off: return "You’ve bought my silence. Let me get my coat."
            return "See those two taps on the roof? That’s my fare. For a dollar I could forget the face that goes with it." if identified else "I’m waiting for a fare. You want a ticket, the window’s over there."
        "bay_lookout": return "If dispatch changes the stand, we move. Only the voice on the loading doors’ line counts."
        "quay_captain": return "I was promised a councillor. Sign him out at the car and I can come back with something for the book."
        "quay_wing": return "She’s the one keeping this crew here. If the captain goes down, I’m telling the wheelman to go."
    return ""

func state():
    return {"phase":phase,"reason":reason,"ending":ending,"identified":identified,"spotted":spotted,"bought_off":bought_off,
        "relay":relay,"challenged":challenged,"deployed":deployed,"called_guard":called_guard,
        "guard_threatened":guard_threatened,"cell_fired":cell_fired,"heard":heard,"standing":standing,"distance":distance,"withdrawn":withdrawn.duplicate()}

func restore(data):
    if data is not Dictionary: data={}
    phase=data.get("phase","watching") if data.get("phase") in STATES else "watching"
    reason=data.get("reason","") if data.get("reason") in REASONS else ""
    ending=data.get("ending","") if data.get("ending") in ENDS else ""
    for key in ["identified","spotted","bought_off","challenged","deployed","called_guard","guard_threatened","cell_fired","heard"]:
        set(key, data.get(key,false)==true)
    relay=data.get("relay","") if data.get("relay") in ["requested","walking"] else ""
    distance=maxf(0.,float(data.get("distance",0.)))
    standing=clampi(int(data.get("standing",0)),0,1)
    withdrawn.clear()
    for id in data.get("withdrawn",[]):
        if id in POSTS and id not in withdrawn: withdrawn.append(id)
