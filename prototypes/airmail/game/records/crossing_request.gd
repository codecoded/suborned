extends RefCounted

const PLACES = {"records":"Records steps", "dispatch":"Dispatch siding"}
const CONTACTS = ["clerk", "porter"]
var via = ""
var passage = ""
var remaining = 0.
var witnesses = []

func can_send(g, contact):
    return via == "" and not g.fire.wiped() and contact in CONTACTS and contact in g.mission.met and g.fire.alive(contact) and g.fire.alive("porter")

func send(g, contact, place):
    if not can_send(g, contact) or place not in PLACES: return false
    if contact == "clerk" and not g.mission.connect_roles("clerk", "porter"): return false
    via = contact
    passage = place
    remaining = 3. if contact == "clerk" else 0.
    if contact not in witnesses: witnesses.append(contact)
    g.mission.mark_changed(contact)
    var site = PLACES[place]
    g.mission.remember("Dispatch is ringing the porter about the crossing at "+site+"." if remaining > 0. else "The porter called for a pedestrian hold at "+site+".")
    return true

func active_passage():
    return passage if remaining <= 0. else ""

func advance(g, dt):
    if via == "": return
    if not g.fire.alive("porter") or (remaining > 0. and not g.fire.alive(via)):
        finish(g, "The crossing request lost its operator. Ordinary signals resume.")
        return
    if remaining <= 0.: return
    remaining = maxf(0., remaining - dt)
    if remaining == 0.:
        g.mission.mark_changed("porter")
        g.mission.remember("The porter took the clerk’s call. The crossing at "+PLACES[passage]+" will stay open to pedestrians.")

func finish(g, message = ""):
    if via == "": return
    g.mission.mark_changed(via)
    via = ""
    passage = ""
    remaining = 0.
    g.mission.remember(message if message != "" else "The pedestrian hold is off. The crossing is back on its ordinary cycle.")

func state():
    return {"via":via,"passage":passage,"remaining":remaining,"witnesses":witnesses.duplicate()}

func restore(data):
    via = data.get("via","")
    passage = data.get("passage","")
    remaining = clampf(data.get("remaining",0.), 0., 3.)
    witnesses = data.get("witnesses",[]).duplicate()
    if via not in CONTACTS or passage not in PLACES:
        via = ""
        passage = ""
        remaining = 0.
