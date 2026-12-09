extends RefCounted

# Public stops on a shift. A stop is an actual place a player can follow the
# resident to. Their employer, home and appointments still come from the graph.
const WORK_ROUNDS = {
    "Fountain Court": ["Fountain Court", "Exchange terrace", "Newsroom frontage", "Café pavement tables"],
    "Exchange terrace": ["Exchange terrace", "Clock hall passage", "Newsroom frontage", "Meridian Tickets"],
    "Station forecourt": ["Station forecourt", "Rocket Market terrace", "Tramworks walk"],
    "Tramworks walk": ["Tramworks walk", "Station forecourt", "Fountain Court", "Rocket Market terrace"],
    "Records steps": ["Records steps", "Dispatch door", "Pneumatic Post", "Records steps", "Clock hall passage"],
    "Dispatch door": ["Dispatch door", "Pneumatic Post", "Records steps"],
    "Rocket Market terrace": ["Rocket Market terrace", "Tramworks walk", "Rocket Market terrace", "Station forecourt"],
    "Orbit Gardens": ["Orbit Gardens", "Palm House", "Pneumatic Post", "Lyric Cinema"],
    "Café pavement tables": ["Café pavement tables", "Exchange terrace", "Fountain Court"],
}
const BREAK_WALKS = {
    "Café pavement tables": ["Café pavement tables", "Fountain Court", "Exchange terrace"],
    "Station forecourt": ["Station forecourt", "Rocket Market terrace", "Tramworks walk"],
    "Tramworks walk": ["Tramworks walk", "Rocket Market terrace"],
    "Rocket Market terrace": ["Rocket Market terrace", "Station forecourt"],
    "Orbit Gardens": ["Orbit Gardens", "Palm House"],
}

static func stops(mode, base):
    if mode == "work": return WORK_ROUNDS.get(base, [base])
    if mode in ["meal", "evening"]: return BREAK_WALKS.get(base, [base])
    return [base]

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
    return "Clock hall passage" if work_site != "Clock hall passage" else "Exchange terrace"

static func pause(w):
    var variation = posmod(w.person.id.hash() + w.round * 7, 12)
    if w.intent[0] in ["meal", "evening"]: return 18. + variation
    if w.intent[2] == "Meridian Tickets": return 4. + variation * .35
    return 5. + variation * .72
