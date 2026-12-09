extends RefCounted

const RocketEntry = preload("res://records/rocket_entry.gd")
const Rounds = preload("res://records/robot_rounds.gd")
# A graph address belongs to the original Harbour survey. Bind it to a public
# approach in this version of the city. An off-map home uses a station entrance.
const BANKS={
    "Café pavement tables":[Vector2(-68,-10),Vector2(-71,-6),Vector2(-66,-15)],
    "Records steps":[Vector2(-6,-1),Vector2(6,1.5),Vector2(8,-3)],
    "Dispatch door":[Vector2(-12,-28),Vector2(-8,-29),Vector2(7,-28)],
    "Meridian Tickets":[Vector2(-51,-4),Vector2(-47,-9),Vector2(-55,-4)],
    "Rocket Market terrace":[Vector2(-74,25),Vector2(-66,26),Vector2(-72,21)],
    "Station forecourt":[Vector2(-55,35),Vector2(-48,36),Vector2(-55,40)],
    "Exchange terrace":[Vector2(-66,-27),Vector2(-73,-27),Vector2(-60,-24)],
    "Orbit Gardens":[Vector2(36,-20),Vector2(41,-23),Vector2(32,-24)],
    "Lyric Cinema":[Vector2(30,-32),Vector2(31,-40),Vector2(39,-28)],
    "Pneumatic Post":[Vector2(46,-4.9),Vector2(51,-5.2),Vector2(42,-5.5)],
    "Palm House":[Vector2(77,-21),Vector2(71,-18),Vector2(74,-25)],
    "Newsroom frontage":[Vector2(-58,-26.4),Vector2(-54,-26),Vector2(-50,-26.3)],
    "Tramworks walk":[Vector2(-49,21),Vector2(-56,20),Vector2(-44,20)],
    "Clock hall passage":[Vector2(-40,-33),Vector2(-44,-29),Vector2(-49,-27)]
}
# A customer needs a clear place on the public side of a counter or beside a
# table. The second point is what they turn towards after walking up to it.
const SERVICE = {
    "Café pavement tables": [
        [Vector2(-69.6,-6.3),Vector2(-71.1,-6.4)],
        [Vector2(-65.3,-19.5),Vector2(-67.2,-19.6)],
        [Vector2(-72.4,-23.2),Vector2(-71.1,-23.6)]],
    "Meridian Tickets": [
        [Vector2(-51.4,-2.24),Vector2(-51.4,-3.72)],
        [Vector2(-48.2,-2.24),Vector2(-48.2,-3.72)],
        [Vector2(-48.08,-9.05),Vector2(-48.08,-5.55)]],
}
const FRONTAGES = {
    "Fountain Court": Vector2(-57.5,-14.), "Exchange terrace": Vector2(-67,-28),
    "Records steps": Vector2(-.7,-3.), "Dispatch door": Vector2(-15.1,-30.6),
    "Rocket Market terrace": Vector2(-75,29), "Station forecourt": Vector2(-53,31),
    "Orbit Gardens": Vector2(36,-20), "Lyric Cinema": Vector2(39,-31),
    "Pneumatic Post": Vector2(48,-3.5), "Palm House": Vector2(77,-20),
    "Newsroom frontage": Vector2(-54,-28), "Tramworks walk": Vector2(-49,27),
    "Clock hall passage": Vector2(-42,-29),
}
const THRESHOLDS=[Vector2(-75,-15.72),Vector2(-73.1,-15),Vector2(-.7,-1.2),Vector2(-15.1,-30.6),Vector2(14.1,-9.8)]
var pavements=preload("res://records/pavement_routes.gd").new()
var slots={}
var occupied={}

func setup(nav):
    pavements.setup(nav)
    slots[RocketEntry.SITE] = PackedVector2Array([RocketEntry.DOORSTEP])
    var service_lanes=[]
    for run in Rounds.RUNS:
        var stops=run[4]
        for i in stops.size():
            var a=stops[i]
            var b=stops[(i+1)%stops.size()]
            service_lanes.append([a,b,Rect2(a,Vector2.ZERO).expand(b).grow(1.1)])
    # Visitors stop within arm's reach of the basin, facing the water. Its
    # paved north-west approach carries the cell and through pedestrians.
    var rim=PackedVector2Array()
    for angle in [12.,48.,150.,246.,300.]:
        var at=nav.FOUNTAIN+Vector2.RIGHT.rotated(deg_to_rad(angle))*4.12
        if pavements.clear(at) and off_service_lane(at,service_lanes): rim.append(at)
    slots["Fountain Court"]=rim
    for site in BANKS:
        var points=PackedVector2Array()
        if SERVICE.has(site):
            for pair in SERVICE[site]:
                if pavements.clear(pair[0]) and not near_threshold(pair[0]) and off_service_lane(pair[0],service_lanes): points.append(pair[0])
            slots[site]=points
            continue
        for origin in BANKS[site]:
            # Stand along the frontage, leaving its perpendicular approach open.
            var normal=origin.direction_to(FRONTAGES[site])
            var along=normal.orthogonal() if normal.length_squared()>.5 else Vector2.RIGHT
            for offset in [0.,1.35,-1.35,2.70,-2.70,4.05,-4.05]:
                var p=origin+along*offset
                if not nav.clear(p) or nav.rooms.at_room(p)!="" or near_threshold(p): continue
                if not pavements.clear(p): continue
                if not off_service_lane(p,service_lanes): continue
                if points.is_empty() or not Array(points).any(func(other):return other.distance_squared_to(p)<1.55):
                    points.append(p)
        slots[site]=points

static func off_service_lane(p,lanes):
    for lane in lanes:
        if not lane[2].has_point(p): continue
        if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,lane[0],lane[1]))<1.1*1.1: return false
    return true

static func near_threshold(p):
    return THRESHOLDS.any(func(other):return other.distance_squared_to(p)<5.)

static func site_for(address,doing):
    if doing=="home" and RocketEntry.serves(address): return RocketEntry.SITE
    if "sunset-coffee" in address: return "Station forecourt"
    if "meridian-court" in address: return "Exchange terrace"
    if "pier-" in address or "ferry" in address: return "Tramworks walk"
    if "-orbit-" in address: return "Orbit Gardens"
    if "cafe" in address or "coffee" in address: return "Café pavement tables"
    if "office" in address or "official" in address or "records" in address:
        return "Dispatch door" if "bay" in address or "official" in address else "Records steps"
    if address=="beyond" or "platform" in address or "commuter" in address: return "Station forecourt"
    if "garden" in address or "pylon" in address: return "Orbit Gardens"
    if "market" in address or "rocket" in address or "lantern" in address: return "Rocket Market terrace"
    if "meridian" in address or "kiosk" in address or "ticket" in address: return "Meridian Tickets"
    if "quay" in address or "pier" in address or "ferry" in address: return "Fountain Court"
    if "circus" in address or "lamplight" in address: return "Lyric Cinema"
    if "apron" in address or "southside" in address: return "Tramworks walk"
    if "orbit" in address or "sphere" in address: return "Clock hall passage"
    return "Exchange terrace" if doing!="commute" else "Station forecourt"

func release(id):
    occupied.erase(id)

func face_frontage(w):
    var site=w.intent[2]
    var look=FRONTAGES.get(site)
    for pair in SERVICE.get(site,[]):
        if w.life_goal.distance_squared_to(pair[0])<.05:
            look=pair[1]
            break
    if look!=null and w.at.distance_squared_to(look)>.12:
        w.yaw=atan2(look.x-w.at.x,look.y-w.at.y)

func origin(site,seed):
    var points=slots[site]
    return null if points.is_empty() else points[posmod(seed,points.size())]

# Start part-way along a real route. Skip road surfaces, obstructed paving and
# occupied seats even when the shortest path crosses a junction or terrace.
func opening(people,w,start,path,goal):
    var id=w.person.id
    var fraction=.12+.77*posmod(id.hash(),101)/100.
    var nodes=PackedVector2Array([start])
    nodes.append_array(path)
    var length=0.
    for i in range(1,nodes.size()): length+=nodes[i-1].distance_to(nodes[i])
    var candidates=[]
    var covered=0.
    for i in range(1,nodes.size()):
        var a=nodes[i-1]
        var b=nodes[i]
        var segment=a.distance_to(b)
        var t=clampf(length*fraction-covered,0.,segment)
        var p=a.move_toward(b,t)
        candidates.append([absf(covered+t-length*fraction),p,i])
        covered+=segment
    candidates.sort_custom(func(a,b):return a[0]<b[0])
    for candidate in candidates:
        var p=candidate[1]
        if not pavements.clear(p) or not people.crowd_alarm.pavement.any(func(plot):return plot.has_point(p)): continue
        if not people.pavement.neighbours(-1,p,.85).is_empty() or not people.can_spawn(p,[]): continue
        var tail=path.slice(candidate[2]-1)
        while not tail.is_empty() and p.distance_squared_to(tail[0])<.0025: tail.remove_at(0)
        return [p,tail]
    var room=people.pavement.neighbours(-1,w.at,3.).map(func(body):return body[0])
    var fallback=people.safe_spawn(w.at,room)
    return [fallback,route(fallback,goal)]

func reserve(id,site,seed,near=null):
    # A doorway is shared in succession. Walkers still yield to bodies using it.
    if site==RocketEntry.SITE:
        release(id)
        return RocketEntry.DOORSTEP
    var points=slots[site]
    if points.is_empty(): return null
    var best=null
    var score=INF
    var start=posmod(int(seed),points.size())
    for i in points.size():
        var p=points[(start+i)%points.size()]
        var clear=true
        for owner in occupied:
            if owner!=id and p.distance_squared_to(occupied[owner])<1.42:
                clear=false
                break
        if not clear: continue
        if near==null: best=p; break
        var cost=p.distance_squared_to(near)
        if cost<score: best=p; score=cost
    if best!=null: occupied[id]=best
    return best

# A full counter across town is still somewhere to walk to. Stop short of the
# occupied frontage on its own pavement, then try for a place from there.
func approach_path(at,site,seed):
    var points=slots[site]
    for i in points.size():
        var goal=points[posmod(seed+i,points.size())]
        var path=route(at,goal)
        if path.is_empty(): continue
        var setback=2.8
        while not path.is_empty():
            var b=path[-1]
            path.remove_at(path.size()-1)
            var a=at if path.is_empty() else path[-1]
            var length=a.distance_to(b)
            while setback<length:
                var hold=b.move_toward(a,setback)
                if pavements.plots.any(func(plot):return plot.has_point(hold)) and not near_threshold(hold):
                    if hold.distance_squared_to(a)>.01: path.append(hold)
                    return path
                setback+=.5
            setback-=length
        break # Already on the approach to this frontage.
    return PackedVector2Array()

func route(start,goal):
    return pavements.route(start,goal)
