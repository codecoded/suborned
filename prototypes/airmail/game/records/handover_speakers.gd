extends RefCounted

# These two Quay walkers already draw a civic suit and a café uniform. Keep
# all 48 Records circuit slots on their established routes through its doors.
# The first two points are work positions. The third is shelter off the route.
const SLOTS = {"driver": 48, "waitress": 50}
const POSTS = {
    "waitress": [Vector2(-75.05, -13.92), Vector2(-73.55, -16.16), Vector2(-68.5, -14.3)],
    "driver": [Vector2(12.5, -11.), Vector2(12.1, -9.4), Vector2(9.25, -7.0)],
}
const SPEAKING_DISTANCE = 2.15
var residents = {}
var claimed = {}

func prepare(people):
    for role in SLOTS:
        var person_id = people.DATA.data.scout_reads[role].partner
        for resident in people.DATA.data.shift:
            if resident.id == person_id:
                residents[SLOTS[role]] = resident
                claimed[person_id] = true
                break
        people.pavement.set_foot(SLOTS[role], POSTS[role][0])

func resident_for(slot, shift):
    if residents.has(slot): return residents[slot]
    var pick = slot * 2 % shift.size()
    while claimed.has(shift[pick].id): pick = (pick + 1) % shift.size()
    return shift[pick]

func face_colleague(people, role, dt):
    var w = people.walkers[SLOTS[role]]
    var actor = people.nodes[role]
    var heading = w.at - people.point(actor)
    if not w.has("flee_until") and people.on_ground(role) and heading.length_squared() <= SPEAKING_DISTANCE * SPEAKING_DISTANCE:
        actor.rotation.y = lerp_angle(actor.rotation.y, atan2(heading.x, heading.y), 1. - exp(-6. * dt))

func position_for(people, role):
    if not SLOTS.has(role) or not people.on_ground(role) or not people.nodes[role].visible or not people.paths[role].is_empty(): return null
    var w = people.walkers[SLOTS[role]]
    if w.has("flee_until"): return null
    var partner = people.point(people.nodes[role])
    if w.at.distance_squared_to(partner) > SPEAKING_DISTANCE * SPEAKING_DISTANCE: return null
    if not people.nav.levels.walk.fixtures.open_span(w.at, partner): return null
    return people.to_global(people.place(w.at))

func return_to_work(people, w):
    if not w.has("flee_until") or w.flee_until > people.update_clock: return
    w.erase("flee_until")
    w.erase("flee_route")
    w.stop = 0
    w.wait = 0.
    w.path = people.nav.route(w.at, w.circuit[0])

func at_work(people, w, clock):
    if w.has("flee_until"): return
    # Only advance a work round after reaching the current stop. A blocked
    # return retries through the same pavement, vehicle and signal checks.
    if w.at.distance_squared_to(w.circuit[w.stop]) < .04:
        w.stop = 1 - w.stop
        var minute = fposmod(17 * 60 + 24 + clock * .35, 1440.)
        var duty = "home"
        for stop in w.person.stops:
            if stop["from"] <= minute: duty = stop.doing
        w.wait = 43. if duty == "work" else 31.
    else:
        w.wait = .6
    w.path = people.nav.route(w.at, w.circuit[w.stop])
