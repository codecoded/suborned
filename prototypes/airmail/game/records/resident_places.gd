extends RefCounted

const RocketEntry = preload("res://records/rocket_entry.gd")
# A graph address belongs to the original Harbour survey. Bind it to a public
# approach in this version of the city. An off-map home uses a station entrance.
const BANKS={
    "Fountain Court":[Vector2(-65,-6),Vector2(-48,-4),Vector2(-58,-8)],
    "Café pavement tables":[Vector2(-68,-10),Vector2(-71,-6),Vector2(-66,-15)],
    "Records steps":[Vector2(-6,-1),Vector2(6,1.5),Vector2(8,-3)],
    "Dispatch door":[Vector2(-12,-28),Vector2(-8,-29),Vector2(7,-28)],
    "Meridian Tickets":[Vector2(-51,-4),Vector2(-47,-9),Vector2(-55,-4)],
    "Rocket Market terrace":[Vector2(-74,25),Vector2(-66,26),Vector2(-72,21)],
    "Station forecourt":[Vector2(-55,35),Vector2(-48,36),Vector2(-55,40)],
    "Exchange terrace":[Vector2(-66,-27),Vector2(-73,-27),Vector2(-60,-24)],
    "Orbit Gardens":[Vector2(36,-20),Vector2(41,-23),Vector2(32,-24)],
    "Lyric Cinema":[Vector2(30,-32),Vector2(31,-40),Vector2(39,-28)],
    "Tramworks walk":[Vector2(-49,21),Vector2(-56,20),Vector2(-44,20)],
    "Clock hall passage":[Vector2(-40,-33),Vector2(-44,-29),Vector2(-49,-27)]
}
const THRESHOLDS=[Vector2(-75,-15.72),Vector2(-73.1,-15),Vector2(-.7,-1.2),Vector2(-15.1,-30.6),Vector2(14.1,-9.8)]
var slots={}
var occupied={}

func setup(nav):
    slots[RocketEntry.SITE] = PackedVector2Array([RocketEntry.DOORSTEP])
    for site in BANKS:
        var points=PackedVector2Array()
        for origin in BANKS[site]:
            for i in 32:
                var p=origin+Vector2.RIGHT.rotated(i*2.399963)*sqrt(float(i))*.63
                if not nav.clear(p) or nav.rooms.at_room(p)!="" or near_threshold(p): continue
                if points.is_empty() or not Array(points).any(func(other):return other.distance_squared_to(p)<1.55):
                    points.append(p)
        slots[site]=points

static func near_threshold(p):
    return THRESHOLDS.any(func(other):return other.distance_squared_to(p)<5.)

static func site_for(address,doing):
    if doing=="home" and RocketEntry.serves(address): return RocketEntry.SITE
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

# Remove the alternating horizontal/diagonal grid steps that made a long walk
# look like a series of tiny turns. Test the whole shortcut, including both
# neighbours at a diagonal corner, on the same walk grid used by the pathfinder.
static func route(nav,start,goal):
    var path=nav.route(start,goal)
    if path.size()<3: return path
    var grid=nav.levels.walk.grid(nav.levels.walk.region_at(goal),0)
    var result=PackedVector2Array()
    var anchor=start
    var index=0
    while index<path.size():
        var last=mini(index+10,path.size()-1)
        while last>index and not clear_span(grid,nav.levels.walk.fixtures,anchor,path[last]): last-=1
        anchor=path[last]
        result.append(anchor)
        index=last+1
    return result

static func clear_span(grid,fixtures,a,b):
    var cell_size=grid.cell_size.x
    var count=maxi(1,ceili(a.distance_to(b)/(cell_size*.4)))
    var old=Vector2i((a/cell_size).round())
    for i in range(1,count+1):
        var tile=Vector2i((a.lerp(b,float(i)/count)/cell_size).round())
        if tile==old: continue
        if not grid.is_in_boundsv(tile) or grid.is_point_solid(tile): return false
        if tile.x!=old.x and tile.y!=old.y and (grid.is_point_solid(Vector2i(old.x,tile.y)) or grid.is_point_solid(Vector2i(tile.x,old.y))): return false
        old=tile
    return fixtures.open_span(a,b)
