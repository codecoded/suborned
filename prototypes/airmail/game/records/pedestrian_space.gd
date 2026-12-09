extends RefCounted

# Feet are indexed in occupied nearby squares. A walker reserves its new position
# before the next one moves, including at a stop or while a conversation is open.
const RADIUS = .29
const SPACE = RADIUS*2.
const BIN = 1.5
var zones = {}
var positions = {}
var last_feet = {}
var velocities = {}

func sample_motion(dt):
    for id in positions:
        var at=positions[id]
        velocities[id]=((at-last_feet.get(id,at))/dt).limit_length(4.5)
    last_feet=positions.duplicate()


static func cell(p): return Vector2i((p/BIN).floor())

func set_foot(id, at):
    var next=cell(at)
    if positions.has(id):
        var old=cell(positions[id])
        if old==next:
            positions[id]=at
            return
        remove(id)
    if not zones.has(next): zones[next]=[]
    zones[next].append(id)
    positions[id]=at

func remove(id):
    if not positions.has(id): return
    var old=cell(positions[id])
    zones[old].erase(id)
    if zones[old].is_empty(): zones.erase(old)
    positions.erase(id)

func neighbours(id, at, radius, motion=false):
    var near=[]
    var low=cell(at-Vector2.ONE*radius)
    var high=cell(at+Vector2.ONE*radius)
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1):
            var group=zones.get(Vector2i(x,z))
            if group==null: continue
            for other in group:
                # A mission can supply a StringName for the same named character.
                # Integer extra 1 and the Fixer's string "1" remain distinct.
                if (other is int)==(id is int) and other==id: continue
                if at.distance_squared_to(positions[other])<radius*radius:
                    near.append([positions[other],RADIUS,velocities.get(other,Vector2.ZERO),other,last_feet.get(other,positions[other])] if motion else [positions[other],RADIUS])
    return near

static func hits(at: Vector2, proposed: Vector2, neighbours, radius=RADIUS):
    for other in neighbours:
        var p: Vector2=other[0]
        var segment=proposed-at
        var len_sq=segment.length_squared()
        if len_sq<.0000001: continue
        var t=clampf((p-at).dot(segment)/len_sq,0.,1.)
        if t>0. and p.distance_squared_to(at+t*segment)<(other[1]+radius)*(other[1]+radius): return true
    return false

# Try a short step around an occupied centre. Only consider moves which improve
# separation and remain on this floor, outside fixed geometry and traffic.
static func slide(people,at,towards,distance,others):
    var direction=at.direction_to(towards)
    for angle in [.65,-.65,1.15,-1.15,1.57,-1.57,2.15,-2.15]:
        var p=at+direction.rotated(angle)*minf(.20,distance)
        if hits(at,p,others) or not people.nav.clear(p) or not people.nav.levels.walk.fixtures.open_span(at,p): continue
        if people.traffic and not people.traffic.entering(at,p): continue
        return p
    return at

var requests = {}

func request_room(walker, at, heading, now, residents=[]):
    var player_order=not walker is int and str(walker).is_valid_int()
    var low=cell(at-Vector2.ONE*3.)
    var high=cell(at+Vector2.ONE*3.)
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1):
            var group=zones.get(Vector2i(x,z))
            if group==null: continue
            for id in group:
                if not residents.is_empty():
                    if not id is int or id==walker or requests.has(id): continue
                    var w=residents[id]
                    if not w.get("arrived",false) or w.has("flee_until") or not w.has("intent") or w.intent[3]!="": continue
                    if not hits(at,at+heading*.9,[[positions[id],RADIUS]]): continue
                if not id is int and (not player_order or not str(id).is_valid_int() or str(id)==str(walker)): continue
                var delta=positions[id]-at
                if delta.dot(heading)>-.05 and delta.length_squared()<9. and absf(delta.cross(heading))<1.02:
                    requests[id]=[at,heading,now+.95]

func step_aside(people, id, at, now, distance):
    if not requests.has(id): return at
    var req=requests[id]
    if now>req[2]:
        requests.erase(id)
        return at
    var side=req[1].orthogonal()
    var offset=(at-req[0]).dot(side)
    if absf(offset)>=.91: return at
    if offset<0.: side=-side
    var near=people.bodies_near(id,at)
    for steer in [side,side+req[1]*.65,side-req[1]*.65,req[1],-side]:
        var p=at+steer.normalized()*distance
        if not people.nav.clear(p) or hits(at,p,near) or not people.nav.levels.walk.fixtures.open_span(at,p): continue
        if id is int and not people.walkers[id].has("flee_until") and not people.walkers[id].has("speaks_to") and not people.lives.places.pavements.open_step(at,p): continue
        if people.traffic and not people.traffic.entering(at,p): continue
        return p
    return at
