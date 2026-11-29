extends RefCounted

const PRECINCT = preload("res://roadkit/precinct.json")
const HEIGHT = [0.,9.43,24.]
const TITLES = ["Street", "Exchange Gallery", "Quay Concourse"]
const SPEED = 3.8
var decks = []
var lifts = []
var cabins = []

func _init():
    for v in PRECINCT.data.decks: decks.append(Rect2(v[0],v[1],v[2],v[3]))
    for lift in PRECINCT.data.lifts:
        lifts.append({"name":lift.name,"at":Vector2(lift.at[0],lift.at[1]),"levels":lift.levels.map(func(n): return int(n))})
        cabins.append({"y":0.,"target":0,"dwell":0.})

func contains(p,level):
    return level>=1 and level<=decks.size() and decks[level-1].grow(-.21).has_point(p)

func sill(i,level):
    var at = lifts[i].at
    return at + (Vector2.RIGHT if level==2 else Vector2.DOWN)*1.52

func spine(p,level):
    var rect = decks[level-1]
    return Vector2(p.x,rect.end.y-.72) if level==1 else Vector2(rect.end.x-.72,p.y)

func upper_path(a,b,level):
    if not contains(b,level): return PackedVector2Array()
    var result = PackedVector2Array()
    # The continuous outer aisle skirts the four lift wells on both decks.
    for v in [spine(a,level),spine(b,level),b]:
        if (a if result.is_empty() else result[-1]).distance_squared_to(v)>.0001: result.append(v)
    if result.is_empty(): result.append(b)
    return result

func safe_floor(p,level):
    for i in lifts.size():
        var d = (p-lifts[i].at).abs()
        if level in lifts[i].levels and maxf(d.x,d.y)<1.19: return sill(i,level)
    return p

func path(nav,a,b,level):
    return nav.route(a,b) if level==0 else upper_path(a,b,level)

func journey(nav,at,src,goal,dst,preferred=-1):
    var best = INF
    var chosen = {}
    for i in lifts.size():
        if preferred>=0 and preferred!=i: continue
        var l = lifts[i]
        if not (src in l.levels and dst in l.levels): continue
        var arrival = sill(i,dst)
        var approach = path(nav,at,sill(i,src),src)
        if approach.is_empty(): continue
        var finish = path(nav,arrival,goal,dst)
        if finish.is_empty(): continue
        var cost = length(at,approach)+length(arrival,finish)+absf(cabins[i].y-HEIGHT[src])*.35
        if cost<best:
            best = cost
            chosen = {"lift":i,"source":src,"target":dst,"goal":goal,"stage":"approach","path":approach}
    return chosen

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

func advance(dt,trips,nodes):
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
    return landed
