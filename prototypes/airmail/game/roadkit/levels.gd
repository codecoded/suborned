extends RefCounted

const PRECINCT = preload("res://roadkit/precinct.json")
const Records = preload("res://records/records_plan.gd")
const Walk = preload("res://records/harbour_walk.gd")
static var HEIGHT = Walk.PLAN.data.heights
static var TITLES = Walk.PLAN.data.floorNames
const SPEED = 3.8
var walk = Walk.new()
var lifts = []
var cabins = []
var stairs = Walk.PLAN.data.stairs + Records.flights()
var staff_admitted = false

func _init():
    for lift in Walk.PLAN.data.lifts:
        lifts.append({"name":lift.name,"at":Vector2(lift.shaft.x,lift.shaft.z),"sill":Vector2(lift.x,lift.z),
            "yaw":float(lift.yaw),"levels":lift.stops.map(func(n): return int(n))})
        cabins.append({"y":0.,"target":0,"dwell":0.})

func floor_y(level):
    return Records.floor_y(level) if level>=4 else HEIGHT[level]

func stair_height(stair,level):
    return Records.floor_y(level) if stair.has("records") and level==0 else floor_y(level)

func contains(p,level):
    return level>0 and walk.clear(p,level)

func sill(i,level):
    if i<lifts.size(): return lifts[i].sill
    var stair=stairs[i-lifts.size()]
    var end=stair.a if level==int(stair.a.level) else stair.b
    return Vector2(end.x,end.z)

func upper_path(a,b,level):
    return walk.route(a,b,level)

func safe_floor(p,level):
    for i in lifts.size():
        var d = (p-lifts[i].at).abs()
        if level in lifts[i].levels and maxf(d.x,d.y)<1.19: return sill(i,level)
    return p

func path(nav,a,b,level):
    return nav.route(a,b) if level==0 else upper_path(a,b,level)

func journey(nav,at,src,goal,dst,preferred=-1):
    if walk.region_at(at).get("id")!=walk.region_at(goal).get("id"): return {}
    # Search landings in walking-distance order. Slabs on the same level can be disjoint.
    var queue=[{"point":at,"level":src,"cost":0.,"first":{}}]
    var costs={}
    var walked={}
    while not queue.is_empty():
        queue.sort_custom(func(a,b): return a.cost>b.cost)
        var item=queue.pop_back()
        var level=int(item.level)
        if item.has("key") and item.cost>costs[item.key]: continue
        if level==dst and not item.first.is_empty() and not path(nav,item.point,goal,dst).is_empty():
            var trip=item.first
            if trip.target!=dst or trip.get("more",false): trip.next=[goal,dst]
            trip.erase("more")
            return trip
        for i in lifts.size()+stairs.size():
            if item.first.is_empty() and preferred>=0 and preferred!=i: continue
            var stops=lifts[i].levels if i<lifts.size() else [int(stairs[i-lifts.size()].a.level),int(stairs[i-lifts.size()].b.level)]
            if level not in stops: continue
            if i>=lifts.size() and stairs[i-lifts.size()].get("threshold",false) and level==1 and not staff_admitted: continue
            if i>=lifts.size() and stairs[i-lifts.size()].has("records") and level==0 and src==0 and not nav.reading_admitted and not Records.restricted(at): continue
            var door=sill(i,level)
            if walk.region_at(door).get("id")!=walk.region_at(at).get("id"): continue
            var road_key=Vector3i(item.get("key",Vector2i(-1,0)).x,i,level)
            if not walked.has(road_key): walked[road_key]=path(nav,item.point,door,level)
            var approach=walked[road_key]
            if approach.is_empty(): continue
            for target in stops:
                if target==level: continue
                var cost=item.cost+length(item.point,approach)+absf(floor_y(target)-floor_y(level))
                var key=Vector2i(i,target)
                if cost>=costs.get(key,INF): continue
                costs[key]=cost
                var first=item.first
                if first.is_empty():
                    first={"lift":i,"source":level,"target":target,"goal":goal,"stage":"approach","path":approach}
                else:
                    first=first.duplicate()
                    first.more=true
                queue.append({"key":key,"point":sill(i,target),"level":target,"cost":cost,"first":first})
    return {}

func length(start,points):
    var sum = 0.
    var p = start
    for q in points:
        sum += p.distance_to(q)
        p = q
    return sum

func seating(id):
    var seat = int(id) if id.is_valid_int() else 4
    return [Vector2(-.51,-.42),Vector2(.51,-.42),Vector2(-.51,.43),Vector2(.51,.43),Vector2.ZERO][seat]

func advance(dt,trips,nodes,gaits={}):
    var landed = []
    for i in lifts.size():
        var car = cabins[i]
        var riders = []
        var waiting = []
        for id in trips:
            var trip = trips[id]
            if trip.lift!=i: continue
            if trip.stage=="riding": riders.append(id)
            elif trip.stage=="waiting": waiting.append(id)
        car.y = move_toward(car.y,HEIGHT[int(car.target)],SPEED*dt)
        var docked = absf(car.y-HEIGHT[int(car.target)])<.001
        if docked:
            for id in riders.duplicate():
                if trips[id].target==car.target:
                    trips[id].stage = "landed"
                    riders.erase(id)
                    landed.append(id)
            for id in waiting.duplicate():
                if trips[id].source!=car.target or (not riders.is_empty() and trips[id].target!=trips[riders[0]].target): continue
                trips[id].stage = "riding"
                riders.append(id)
                waiting.erase(id)
                car.dwell = .65
            car.dwell = maxf(0.,car.dwell-dt)
            if car.dwell<=0.:
                if not riders.is_empty(): car.target = trips[riders[0]].target
                elif not waiting.is_empty(): car.target = trips[waiting[0]].source
        for id in riders:
            var node = nodes[id]
            var seat = lifts[i].at+seating(id)
            var position_xz = Vector2(node.position.x,node.position.z).move_toward(seat,dt*4.4)
            node.position = Vector3(position_xz.x,car.y+.045,position_xz.y)
    for id in trips:
        var trip=trips[id]
        if trip.lift<lifts.size() or trip.stage not in ["waiting","riding"]: continue
        var a=sill(trip.lift,trip.source)
        var b=sill(trip.lift,trip.target)
        var stair=stairs[trip.lift-lifts.size()]
        var start=Vector3(a.x,stair_height(stair,trip.source),a.y)
        var finish=Vector3(b.x,stair_height(stair,trip.target),b.y)
        trip.stage="riding"
        var per_second=3.3/start.distance_to(finish)
        if id.is_valid_int() and not gaits.is_empty() and not stair.get("threshold",false):
            var kind="step_up" if finish.y>start.y else "step_down"
            var count=stairs[trip.lift-lifts.size()].risers
            per_second=2./(count*gaits.operatives[int(id)][kind])
        trip.progress=minf(1.,trip.get("progress",0.)+dt*per_second)
        nodes[id].position=start.lerp(finish,trip.progress)+Vector3.UP*.025
        nodes[id].rotation.y=atan2(b.x-a.x,b.y-a.y)
        if trip.progress>=1.:
            trip.stage="landed"
            landed.append(id)
    return landed
