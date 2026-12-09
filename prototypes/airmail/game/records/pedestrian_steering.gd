extends RefCounted

const STEP=1./15.
const HORIZON=1.65
const RANGE=3.9
const DETOUR_TIME=1.6
const Space=preload("res://records/pedestrian_space.gd")

# Project the next few footfalls against nearby traffic. Return a turn angle and
# pace together so that someone yielding turns their shoulders before stopping.
static func intent(w,forward,speed,bodies,dt=STEP):
    var turn=0.
    var pace=1.
    var priority=0.
    var partner=null
    var side=0.
    var right=forward.rotated(PI*.5)
    for body in bodies:
        var delta=body[4]-w.at
        var ahead=delta.dot(forward)
        if ahead<.04: continue
        var other_velocity=body[2]
        var relative=forward*speed-other_velocity
        var closing=relative.length_squared()
        if closing<.02: continue
        var t=delta.dot(relative)/closing
        if t<0. or t>HORIZON: continue
        var clearance=.29+body[1]+.35
        var offset=delta-relative*t
        var miss=offset.length()
        if miss>=clearance: continue
        var importance=(1.-t/HORIZON)*(.45+.55*(1.-miss/clearance))
        if importance<priority: continue
        priority=importance
        partner=body[3]
        var lateral=delta.dot(right)
        var movement_right=other_velocity.dot(right)
        var crossing=absf(movement_right)>.58 and absf(other_velocity.dot(forward))<absf(movement_right)*1.3
        var same_way=other_velocity.dot(forward)>.48 and not crossing
        if crossing:
            # The walker approaching from our right passes in front. Those
            # behind their shoulder can continue past the back of the crossing.
            var gives_way=movement_right<0.
            pace=clampf((ahead-clearance*.82)/(maxf(.85,t+.65)*maxf(speed,.1)),.10,.86) if gives_way else .96
            side=-signf(movement_right)
        elif same_way:
            pace=clampf((other_velocity.length()+maxf(0.,ahead-clearance*1.18)*.52)/maxf(speed,.1),.22,1.)
            side=-signf(lateral) if absf(lateral)>.20 else 1.
        else:
            pace=lerpf(1.,.74,importance)
            side=-signf(lateral) if absf(lateral)>.18 else 1.
        if is_same(w.get("pass_id"),partner): side=w.pass_side
        var gain=.44 if same_way else (.45 if crossing else 1.28)
        turn=side*minf(1.10,gain*(1.-miss/clearance)*(.36+importance))
    if partner!=null:
        w.pass_id=partner
        w.pass_side=side
    else: w.erase("pass_id")
    w.pass_turn=move_toward(w.get("pass_turn",0.),turn,dt*(2.25 if partner!=null else 1.3))
    w.pass_pace=move_toward(w.get("pass_pace",1.),pace,dt*(1.9 if pace<.75 else 1.4))
    return Vector2(w.pass_turn,w.pass_pace)

static func neighbours(people,i,at):
    var nearby=people.pavement.neighbours(i,at,RANGE,true)
    if people.machine:
        for bot in people.machine.robot_zones.get(people.machine.key(at),[]):
            if at.distance_squared_to(bot.at)>RANGE*RANGE: continue
            nearby.append([bot.at,bot.radius+.08,Vector2(sin(bot.yaw),cos(bot.yaw))*bot.speed,bot.body.name,bot.at])
    return nearby

static func walk(people,w,i,path,speed,ordinary):
    var remaining=speed*STEP
    if remaining<.0001: return path
    var bodies=neighbours(people,i,w.at) if ordinary else people.bodies_near(i,w.at)
    var lanes=people.lives.places.pavements
    var steer=Vector2(0.,1.)
    # Keep the first footfalls of a planned detour. Turning immediately back
    # towards the original line pins a walker against the same shoulder.
    var taking_detour=w.get("detour_until",0.)>people.update_clock
    if ordinary and w.at.distance_squared_to(path[0])>.001:
        steer=intent(w,w.at.direction_to(path[0]),speed,bodies)
        if taking_detour: steer.x=0.
        remaining*=steer.y
    while remaining>.0001 and not path.is_empty():
        var aim=path[0]
        var proposed=w.at.move_toward(aim,remaining)
        if ordinary and absf(steer.x)>.012:
            var heading=w.at.direction_to(aim)
            # In an open stretch, look through the next waypoint when passing.
            # Keep the last point exact at a door, table or ticket window.
            if path.size()>1 and w.at.distance_squared_to(aim)<1.1 and lanes.open_step(w.at,path[1]) and not Space.hits(w.at,path[1],bodies):
                path.remove_at(0)
                continue
            var distance=minf(remaining,w.at.distance_to(aim))
            for factor in [1.,.5,0.]:
                var candidate=w.at+heading.rotated(steer.x*factor)*distance
                var lead=w.at+heading.rotated(steer.x*factor)*minf(.37,w.at.distance_to(aim))
                if not lanes.open_step(w.at,lead) or Space.hits(w.at,candidate,bodies): continue
                proposed=candidate
                break
        var vehicle=people.traffic and not people.traffic.space.pedestrian_step(w.at,proposed)
        if people.traffic and not people.traffic.signal_allows(w.at,proposed): break
        var off_pavement=ordinary and not lanes.open_step(w.at,proposed)
        if off_pavement or vehicle or Space.hits(w.at,proposed,bodies):
            w.blocked+=STEP
            if w.blocked>.45+float(i%4)*.06:
                var obstacles=bodies.duplicate()
                if vehicle: obstacles.append_array(people.traffic.nearby_bodies(w.at))
                var alternate=lanes.route(w.at,path[-1],obstacles) if ordinary else people.nav.avoid(w.at,path[-1],obstacles,.34)
                if not alternate.is_empty():
                    path=alternate
                    if ordinary: w.detour_until=people.update_clock+DETOUR_TIME
                elif not vehicle: people.pavement.request_room(i,w.at,w.at.direction_to(aim),people.update_clock,people.walkers)
                w.blocked=0.
            break
        if not ordinary and not people.nav.levels.walk.fixtures.open_span(w.at,proposed): break
        w.blocked=0.
        var moved=w.at.distance_to(proposed)
        w.covered+=moved
        w.at=proposed
        people.pavement.set_foot(i,proposed)
        remaining-=moved
        if w.at.distance_squared_to(aim)>.000025: break
        path.remove_at(0)
    return path
