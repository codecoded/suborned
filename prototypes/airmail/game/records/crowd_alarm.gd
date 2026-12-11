extends RefCounted

# Rows in the shared citizen pose atlas. Measured 2-step Kimodo stride lengths (m) per outfit:
# [d2m, d4, cafe_w2, d5c, d6, el1, cafe_w5, d4b]
const RUN_ROW = 47.
const DUCK_ROW = 60.
const RUN_STRIDE = 1.85
const WALK_STRIDES = [1.75, 1.26, 1.47, 1.59, .80, 1.52, 1.18, 1.37]
const RUN_STRIDES = [2.47, 2.12, 1.84, 1.84, 1.35, 2.09, 1.65, 2.12]

static func walk_stride(outfit: int) -> float:
    return WALK_STRIDES[posmod(outfit, WALK_STRIDES.size())]

static func run_stride(outfit: int) -> float:
    return RUN_STRIDES[posmod(outfit, RUN_STRIDES.size())]
var pavement=[]
var facades=[]

func setup(layout):
    for plot in layout.HARBOUR.data.paving.plots: pavement.append(layout.rect(plot).grow(-.55))
    for mass in layout.HARBOUR.data.masses: facades.append(layout.rect(mass.rect))

func refuge(at):
    if not pavement.any(func(plot):return plot.has_point(at)): return -INF
    for wall in facades:
        var edge=at.clamp(wall.position,wall.end)
        if edge.distance_squared_to(at)<3.3: return 4.
    return 0.

func hear(people, source, radius, startle):
    for i in people.walkers.size():
        var w = people.walkers[i]
        if people.lives.households.has(w.person.id): continue
        var distance = w.at.distance_to(source)
        if distance > radius: continue
        var already = w.has("flee_until")
        w.flee_until = people.update_clock + 8. + fmod(i * .73, 3.)
        if already and (w.get("alarm_source", source).distance_squared_to(source) < 36. or w.at.distance_squared_to(source) > 64.):
            continue
        w.alarm_source = source
        w.flee_route = true
        w.wait = 0.
        if not already:
            people.lives.alarm(w,"interrupted")
            w.alarm_at = people.update_clock + .08 + distance*.009 + fmod(i*.127, maxf(.12,startle*.65))
            w.alarm_pose = 0.
            w.run_blend = 0.

func escape_goal(people, w, i):
    if w.has("speaks_to"): return w.circuit[2]
    var away = w.alarm_source.direction_to(w.at)
    if away.length_squared() < .01: away = Vector2.RIGHT.rotated(float(i))
    var heading = away.rotated(sin(i * 2.4) * .65)
    var candidates = Array(w.circuit)
    # These short local exits let two neighbours split along the pavement even
    # when they normally walk the same circuit.
    for angle in [0., .64, -.64]:
        var spot = w.at + heading.rotated(angle) * (12. + i % 6)
        if people.nav.clear(spot): candidates.append(spot)
    var best = w.at
    var score = -INF
    for p in candidates:
        var delta = p - w.at
        var reach = delta.length()
        if reach < 3. or p.distance_squared_to(w.alarm_source) <= w.at.distance_squared_to(w.alarm_source): continue
        var value = delta.normalized().dot(heading)*11. - absf(reach-15.)*.34 + refuge(p)
        if value > score:
            best = p
            score = value
    return best

func prepare(people, w, i):
    if not w.has("flee_until"): return false
    var now = people.update_clock
    if now >= w.flee_until:
        if w.has("speaks_to"):
            people.speakers.return_to_work(people,w)
        else:
            w.erase("flee_until")
            w.path = people.lives.places.route(w.at,w.get("life_goal",w.circuit[w.stop]))
            w.arrived=false
            people.lives.alarm(w,"resumed")
        for key in ["flee_route","escape_to","alarm_source","alarm_at","resume","run_blend","alarm_pose","duck_phase"]: w.erase(key)
        return false
    if now < w.get("alarm_at",0.): return true
    if w.get("flee_route",false):
        # Spread street path queries across five crowd steps as the sound travels.
        if i % 5 != floori(now/people.STEP) % 5: return true
        w.escape_to = escape_goal(people,w,i)
        w.path = people.nav.route(w.at,w.escape_to)
        w.erase("flee_route")
        w.erase("resume")
    return w.path.is_empty()

func pace(w,i):
    return 3.7 + fmod(i*.39,1.0) if w.has("flee_until") else w.pace

func sample(w,alpha,dt,idle,variant=1.):
    var gap = (1.-alpha)*w.covered
    var outfit = int(w.get("outfit",0))
    if w.has("flee_until"):
        var running = w.covered > .003
        w.run_blend = move_toward(w.get("run_blend",0.), 1. if running else 0., dt*5.5)
        w.alarm_pose = move_toward(w.get("alarm_pose",0.),1.,dt*6.)
        var gait = RUN_ROW + fposmod(w.stride-gap/run_stride(outfit),1.)*12.
        w.duck_phase = fposmod(w.get("duck_phase", float(outfit) * .17) + dt * .48, 1.)
        var duck = DUCK_ROW + w.duck_phase * 12.
        if w.run_blend > .001: return Color(gait/64.,duck/64.,w.run_blend,variant)
        return Color(duck/64.,idle/64.,w.alarm_pose,variant)
    var gait = fposmod(w.stride-gap/walk_stride(outfit),1.)*16.
    # The talk cycle is already on the crowd sheet. Take turns gesturing during
    # a real conversation and use the same two pose samples as standing idle.
    var talking=w.get("conversing",false) and w.blend<.05 and idle<24.5
    var gesture=move_toward(w.get("gesture",0.),1. if talking else 0.,dt*3.5)
    w.gesture=gesture
    if gesture>.001 and w.blend<.1:
        return Color((30.+(idle-17.)*1.32)/64.,idle/64.,gesture,variant)
    return Color(gait/64.,idle/64.,w.blend,variant)

func restore(people,at,age,radius):
    for i in people.walkers.size():
        var w=people.walkers[i]
        if w.has("flee_until"):
            w.flee_until=people.update_clock
            prepare(people,w,i)
    if at.is_finite() and age<8.:
        hear(people,at,radius,.25)
        for w in people.walkers:
            if w.has("flee_until"): w.flee_until-=age
