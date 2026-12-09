extends RefCounted

# Indoor levels follow the four public city layers to preserve saved lift and stair IDs.
const DATA = preload("res://records/records_interior.json")
const STUDY = 5
const STAFF = 7
const LEVELS = [0,4,STUDY,6,STAFF]
const RECEPTION = Rect2(-1.32,-9.71,2.64,3.20)
const READING = Rect2(-3.4,-14.71,6.8,5.)
const PORCH = Rect2(-1.34,-6.62,2.68,4.62)
const WICKET = Vector2(0,-9.71)
const TABLE = Rect2(-2.15,-12.70,1.50,1.10)
const READER_CHAIR = Rect2(-1.65,-11.93,.50,.48)
const FRONT_LANDING = Rect2(-7.60,-14.46,3.40,2.04)
const HALF_LANDING = Rect2(-7.60,-19.50,3.40,1.93)
const INDEX = Rect2(-4.22,-15.20,8.17,2.75)
const GROUND_LINK = Rect2(-4.55,-14.07,1.52,1.50)
const PASSAGE = Rect2(-4.20,-23.95,2.00,11.53)
const TURN = Rect2(-8.50,-23.95,6.30,1.70)
const SILL = Vector2(-8.10,-23.10)
const DECK = Vector2(-9.50,-23.10)
const AREA = Rect2(-9.,-24.6,17.6,18.22)
const GRID = Rect2i(-37,-98,56,51)
const OUTLOOKS = {
    "records-enquiries-hall":{"focus":[-.05,2.30,-12.22],"yaw":4.,"pitch":7.,"distance":11.15,"minimumDistance":6.,"interiorPitch":7.},
    "records-appointments-wall":{"focus":[2.49,2.62,-12.69],"yaw":-68.,"pitch":7.,"distance":8.85,"minimumDistance":6.,"interiorPitch":7.},
    "records-index-desk":{"focus":[.08,6.86,-14.88],"yaw":-9.,"pitch":6.,"distance":9.75,"minimumDistance":6.,"interiorPitch":6.},
    "records-toward-square":{"focus":[.04,1.99,-8.94],"yaw":181.,"pitch":5.,"distance":7.88,"minimumDistance":5.,"interiorPitch":5.},
    "records-counter":{"focus":[1.77,2.00,-9.98],"yaw":-26.,"pitch":18.,"distance":5.55,"minimumDistance":5.55},
    "records-reading-room":{"focus":[-.29,1.87,-11.86],"yaw":13.,"pitch":24.,"distance":12.0},
    "records-index":{"focus":[-2.08,6.21,-14.11],"yaw":23.,"pitch":27.,"distance":14.0},
    "records-west-stair":{"focus":[-5.91,4.09,-16.44],"yaw":61.,"pitch":25.,"distance":14.0},
    "records-staff-door":{"focus":[-8.75,10.55,-23.10],"yaw":-106.,"pitch":22.,"distance":12.25}
}
const GRID_STEP = .25

static func floor_y(level):
    var index=LEVELS.find(int(level))
    return lerpf(DATA.data.streetFloor,DATA.data.skywalkFloor,index*.25)

static func lane_position(flight, end):
    var d=DATA.data
    var back=bool(flight%2)
    var rear=float(d.nearZ)-(int(d.risers)-1)*float(d.going)
    return Vector2(d.returnLaneX if back else d.upLaneX, rear if end!=back else d.nearZ)

static func flights():
    var items=[]
    for i in 4:
        var a=lane_position(i,false)
        var b=lane_position(i,true)
        items.append({"name":"Records west stair","records":true,"risers":int(DATA.data.risers),
            "a":{"x":a.x,"z":a.y,"level":LEVELS[i]},"b":{"x":b.x,"z":b.y,"level":LEVELS[i+1]}})
    items.append({"name":"Records staff door","records":true,"threshold":true,"risers":0,
        "a":{"x":SILL.x,"z":SILL.y,"level":STAFF},"b":{"x":DECK.x,"z":DECK.y,"level":1}})
    return items

static func restricted(p):
    return READING.has_point(p) or GROUND_LINK.has_point(p) or FRONT_LANDING.has_point(p)

static func inside_ground(p):
    return RECEPTION.has_point(p) or restricted(p)

static func ground_walkable(p):
    if TABLE.grow(.24).has_point(p) or READER_CHAIR.grow(.24).has_point(p): return false
    if READING.has_point(p):
        if p.y < -14.45 or absf(p.x)>3.15: return GROUND_LINK.grow(-.13).has_point(p)
        if p.y > -11.04 and p.x > .95: return false # Counter and its occupied service bay.
        if p.y > WICKET.y-.22 and absf(p.x)>.72: return false
        return true
    if RECEPTION.has_point(p): return absf(p.x)<1.05 and (p.y>WICKET.y+.22 or absf(p.x)<.72)
    return GROUND_LINK.grow(-.10).has_point(p) or FRONT_LANDING.grow(-.10).has_point(p) or PORCH.has_point(p)

static func floor_contains(p,level):
    if level in [4,6]: return HALF_LANDING.grow(-.10).has_point(p)
    if level==STUDY:
        return FRONT_LANDING.grow(-.10).has_point(p) or Rect2(-4.45,-13.95,.63,1.2).has_point(p) or (INDEX.grow(-.19).has_point(p) and not Rect2(.0,-15.25,3.75,1.13).has_point(p))
    if level==STAFF:
        return FRONT_LANDING.grow(-.10).has_point(p) or Rect2(-4.45,-13.95,.65,1.2).has_point(p) or PASSAGE.grow(-.16).has_point(p) or TURN.grow(-.16).has_point(p) or Rect2(-4.01,-22.55,1.6,.60).has_point(p)
    return false

static func floor_grid(level):
    var grid=AStarGrid2D.new()
    grid.region=GRID
    grid.cell_size=Vector2.ONE*GRID_STEP
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    grid.fill_solid_region(GRID,true)
    for x in range(GRID.position.x,GRID.end.x):
        for z in range(GRID.position.y,GRID.end.y):
            var id=Vector2i(x,z)
            if floor_contains(Vector2(id)*GRID_STEP,level): grid.set_point_solid(id,false)
    return grid

static func migrate(p):
    # Layouts through 14 placed reception on the porch. Move only the former rooms.
    if Rect2(-1.32,-6.15,2.64,3.20).has_point(p): return p+Vector2(0,-3.56)
    if Rect2(-3.4,-10.35,6.8,5.).has_point(p):
        var result=p+Vector2(0,-4.36)
        if TABLE.grow(.28).has_point(result): result.x=TABLE.end.x+.42
        return result
    return p

static func room_for(p,layer,trip):
    if layer>=4 or (not trip.is_empty() and trip.get("stage")=="riding" and trip.get("lift",-1)>=0 and (trip.get("source",0)>=4 or trip.get("target",0)>=4)):
        return "records_door"
    return "records_door" if layer==0 and inside_ground(p) else ""

static func migrate_save(data):
    if int(data.get("layout",1))>=15: return data
    var copy=data.duplicate(true)
    var transit=copy.get("transit")
    if not transit is Dictionary: transit={}
    for pair in [[copy.actors,transit.get("layers",{})],[copy.aims,transit.get("goals",{})],[copy.get("formation",{}),transit.get("goals",{})],[copy.story.get("targets",{}),{}]]:
        for id in pair[0]:
            if int(pair[1].get(id,0))==0: pair[0][id]=migrate_xy(pair[0][id])
    for ride in transit.get("rides",{}).values():
        if int(ride.target)==0: ride.goal=migrate_xy(ride.goal)
        if ride.has("next") and int(ride.next[2])==0:
            var xy=migrate_xy(ride.next)
            ride.next=[xy[0],xy[1],0]
    return copy

static func migrate_xy(values):
    var p=migrate(Vector2(values[0],values[1]))
    return [p.x,p.y]
