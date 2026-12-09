extends RefCounted

# Public stops on a shift. A stop is an actual place a player can follow the
# resident to. Their employer, home and appointments still come from the graph.
# Each workplace has a local supply stop and a public counter it serves.
# The same kitchen can send a cook for stock and a server to the tables.
const LOCAL_CALLS = {
    "Café pavement tables":["Rocket Market terrace","Fountain Court"],
    "Fountain Court":["Rocket Market terrace","Café pavement tables"],
    "Exchange terrace":["Rocket Market terrace","Café pavement tables"],
    "Station forecourt":["Rocket Market terrace","Tramworks walk"],
    "Rocket Market terrace":["Station forecourt","Tramworks walk"],
    "Tramworks walk":["Rocket Market terrace","Station forecourt"],
    "Orbit Gardens":["Palm House","Lyric Cinema"],
}
const BREAK_STOPS = {
    "Café pavement tables":"Fountain Court", "Exchange terrace":"Newsroom frontage",
    "Station forecourt":"Rocket Market terrace", "Tramworks walk":"Station forecourt",
    "Rocket Market terrace":"Station forecourt", "Orbit Gardens":"Palm House",
}
const WORK_VISIT = {
    "Pneumatic Post":"Collecting the office post", "Dispatch door":"Delivering the files",
    "Records steps":"At the public records counter", "Meridian Tickets":"Checking the departure board",
    "Palm House":"Tending the planting", "Newsroom frontage":"Collecting the evening edition",
}

static func stops(mode,base,person):
    if mode in ["meal","evening"]:
        return [base,BREAK_STOPS[base]] if BREAK_STOPS.has(base) else [base]
    if mode!="work": return [base]
    var local=LOCAL_CALLS.get(base,[base,"Clock hall passage"])
    match person.job:
        "clerk","booking-clerk":
            return [base,"Dispatch door",base,"Pneumatic Post"] if base=="Records steps" else [base,"Meridian Tickets","Pneumatic Post"]
        "cook","fruiterer": return [base,local[0]]
        "flower-seller": return [base,"Palm House" if base=="Orbit Gardens" else "Exchange terrace",base,local[0]]
        "server": return [base,local[1]]
        "keeper": return [base,local[0],base,"Pneumatic Post"]
        "attendant","tram-conductor","ferry-porter": return [base,"Meridian Tickets",base,"Station forecourt"]
        "guard": return [base,"Dispatch door","Records steps"]
        _: return [base]

static func workplace_activity(w):
    var site=w.intent[2]
    if site=="Fountain Court": return "Taking a break by the fountain"
    if site=="Rocket Market terrace":
        if w.person.job=="cook": return "Collecting kitchen supplies"
        if w.person.job=="fruiterer": return "Checking the fruit delivery"
    if site=="Café pavement tables" and w.person.job=="server": return "Serving the pavement tables"
    if site=="Palm House" and w.person.job!="flower-seller": return "At the Palm House"
    return WORK_VISIT.get(site,"On shift at "+site)

static func phase(person):
    # Serial numbers give neighbouring shifts different legs of the same round.
    return int(person.id.get_slice("-", person.id.count("-"))) + posmod(person.work.hash(), 7)

static func outfit(index):
    # Each batch still owns exactly one slot per eight residents. Keep the two
    # speaking partners and the Rocket Market regulars in their familiar clothes.
    const SHIFTS=[1,3,0,0,5,6,0,0]
    return (index+SHIFTS[(index>>3)%SHIFTS.size()])%8

static func opening_origin(dest, stops_today, leg, work_site):
    if stops_today.size() > 1:
        return stops_today[posmod(leg - 1, stops_today.size())]
    if dest[2] != work_site: return work_site
    return "Station forecourt" if work_site != "Station forecourt" else "Tramworks walk"

static func pause(w):
    var variation = posmod(w.person.id.hash() + w.round * 7, 12)
    if w.intent[2]=="Fountain Court": return (8. if w.intent[0] in ["meal","evening"] else 3.) + variation*.24
    if w.intent[0] in ["meal", "evening"]: return 18. + variation
    if w.intent[2] == "Meridian Tickets": return 4. + variation * .35
    if w.intent[0]=="work" and w.intent[2] in ["Dispatch door","Pneumatic Post"]: return 6.+variation*.45
    return 9. + variation * .72
