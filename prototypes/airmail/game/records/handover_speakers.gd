extends RefCounted

# These two Quay walkers already draw a civic suit and a café uniform. Keep
# their relationship and work positions independent of ambient resident trips.
# The first two points are work positions. The third is shelter off the route.
const SLOTS = {"driver": 48, "waitress": 50}
const POSTS = {
    "waitress": [Vector2(-75.05, -13.92), Vector2(-73.55, -16.16), Vector2(-68.5, -14.3)],
    "driver": [Vector2(12.5, -11.), Vector2(12.1, -9.4), Vector2(9.25, -7.0)],
}
const SPEAKING_DISTANCE = 2.15
var residents = {}

func prepare(people):
    for role in SLOTS:
        var person_id = people.DATA.data.scout_reads[role].partner
        for resident in people.DATA.data.shift:
            if resident.id == person_id:
                residents[SLOTS[role]] = resident
                break
        people.pavement.set_foot(SLOTS[role], POSTS[role][0])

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

func listening_state(people, role):
    if position_for(people, role) == null: return {}
    var w = people.walkers[SLOTS[role]]
    return {"at":[w.at.x,w.at.y], "stop":w.stop, "wait":maxf(0.,w.wait)}

func restore_listener_partner(people, role, saved):
    if not SLOTS.has(role) or saved is not Dictionary: return
    var coords = saved.get("at")
    if coords is not Array or coords.size() != 2: return
    if not (coords[0] is float or coords[0] is int) or not (coords[1] is float or coords[1] is int): return
    var at = Vector2(coords[0],coords[1])
    var partner = people.point(people.nodes[role])
    if not at.is_finite() or at.distance_to(partner) > SPEAKING_DISTANCE: return
    var slot = SLOTS[role]
    var occupied = people.pavement.neighbours(slot,at,3.).map(func(body): return body[0])
    at = people.safe_spawn(at,occupied)
    if at.distance_to(partner) > SPEAKING_DISTANCE or not people.nav.levels.walk.fixtures.open_span(at,partner): return
    var w = people.walkers[slot]
    w.at = at
    w.prev = at
    w.stop = clampi(int(saved.get("stop",0)),0,1)
    w.wait = clampf(float(saved.get("wait",0.)),0.,43.)
    w.blocked = 0.
    w.covered = 0.
    w.blend = 0.
    var toward = partner-at
    w.yaw = atan2(toward.x,toward.y)
    w.facing = w.yaw
    for key in ["flee_until","flee_route","resume"]: w.erase(key)
    w.path = people.nav.route(at,w.circuit[w.stop])
    people.pavement.set_foot(slot,at)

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
        var duty=people.lives.due(w.person,people.lives.START_MINUTE+floori(clock/12.))[0]
        w.wait = 43. if duty == "work" else 31.
    else:
        w.wait = .6
    w.path = people.nav.route(w.at, w.circuit[w.stop])

func duty_aside(people,w,step):
    if step==w.at or not w.has("speaks_to") or w.has("flee_until"): return step
    var partner=people.point(people.nodes[w.speaks_to])
    if step.distance_squared_to(partner)<SPEAKING_DISTANCE*SPEAKING_DISTANCE and people.nav.levels.walk.fixtures.open_span(step,partner): return step
    # Do not vacate a conversation post to stand on the wrong side of a counter.
    return w.at

func at_speaking_post(people,w):
    var partner=people.point(people.nodes[w.speaks_to])
    return w.at.distance_squared_to(partner)<=SPEAKING_DISTANCE*SPEAKING_DISTANCE and people.nav.levels.walk.fixtures.open_span(w.at,partner)
