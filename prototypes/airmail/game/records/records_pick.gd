extends RefCounted

const P = preload("res://records/records_plan.gd")
const REGISTER=Vector2(1.16,-13.67)
const LAND = Vector2(-5.78,-13.29)

static func target(g,origin,ray):
    var hall=g.world.records_hall
    var level=int(g.people.layers[str(g.active)])
    var d=P.DATA.data
    var door=Plane(Vector3.RIGHT,float(d.westWallX)).intersects_ray(origin,ray)
    if door!=null and absf(door.z-d.staffDoorZ)<d.staffDoorWidth*.52 and door.y>d.skywalkFloor and door.y<d.skywalkFloor+d.staffDoorHeight:
        if level==P.STAFF or (level==1 and origin.x<d.westWallX):
            return {"kind":"door","at":door,"level":1 if level==P.STAFF else P.STAFF,"point":P.DECK if level==P.STAFF else P.SILL,"label":"West skywalk" if level==P.STAFF else "Staff entrance"}
    if not hall.inside: return {}
    if hall.lifts[P.STUDY].visible:
        var y=P.floor_y(P.STUDY)
        var book=AABB(Vector3(.77,y+1.10,-14.49),Vector3(.78,.37,.59)).intersects_ray(origin,ray)
        if book!=null and (level==P.STUDY or absf(g.camera_height-y)<.8):
            return {"kind":"register","point":REGISTER,"level":P.STUDY,"at":book,"label":"Read district index"}
    var nearest=INF
    var best={}
    for floor_level in P.LEVELS:
        if not hall.lifts[floor_level].visible or P.floor_y(floor_level)>maxf(g.camera_height+1.6,g.people.nodes[str(g.active)].position.y+1.6): continue
        var hit=Plane(Vector3.UP,P.floor_y(floor_level)).intersects_ray(origin,ray)
        if hit==null: continue
        var at=Vector2(hit.x,hit.z)
        var fits=P.ground_walkable(at) if floor_level==0 else P.floor_contains(at,floor_level)
        var distance=origin.distance_squared_to(hit)
        if fits and distance<nearest:
            nearest=distance
            best={"kind":"floor","at":hit,"level":floor_level,"point":at}
    var feet_y=g.people.nodes[str(g.active)].position.y
    for i in 4:
        if not hall.flights[i].visible or P.floor_y(P.LEVELS[i])>maxf(g.camera_height+1.5,feet_y+1.5): continue
        var a=P.lane_position(i,false)
        var b=P.lane_position(i,true)
        var bottom=P.floor_y(P.LEVELS[i])
        var top=P.floor_y(P.LEVELS[i+1])
        var start=Vector3(a.x,bottom,a.y)
        var end=Vector3(b.x,top,b.y)
        var normal=start.direction_to(end).cross(Vector3.RIGHT).normalized()
        var hit=Plane(normal,start).intersects_ray(origin,ray)
        if hit==null: continue
        if absf(hit.x-a.x)>d.width*.57 or hit.z<minf(a.y,b.y) or hit.z>maxf(a.y,b.y): continue
        var distance=origin.distance_squared_to(hit)
        if distance>=nearest: continue
        var low=P.LEVELS[i-i%2]
        var high=P.LEVELS[i-i%2+2]
        var dst=high if feet_y<(bottom+top)*.5 else low
        var title={0:"Reading room",P.STUDY:"Index gallery",P.STAFF:"Staff gallery"}[dst]
        nearest=distance
        best={"kind":"stair","at":hit,"level":dst,"point":LAND,"label":title}
    return best

static func click(g,hit):
    if hit.kind=="door" and hit.level==P.STAFF and not g.nav.levels.staff_admitted:
        g.feedback("Staff entrance. Arthur can vouch for the cell at Records Square.")
        return true
    if hit.kind=="register":
        g.cancel_talk()
        if g.people.walk(str(g.active),REGISTER,P.STUDY):
            g.observations.cancel(g.active)
            g.pending="records_index"
            g.follow=true
        return true
    var preferred=-1
    if hit.kind=="door": preferred=g.nav.levels.lifts.size()+g.nav.levels.stairs.size()-1
    if not g.move_to(hit.point,hit.level,preferred): g.feedback("The appointment wicket is closed." if not g.nav.reading_admitted else "Choose a clear landing.")
    return true

static func consult(g):
    var id=str(g.active)
    if g.people.layers[id]!=P.STUDY or g.location(id).distance_to(REGISTER)>.92:
        if not g.people.aims.has(id): g.pending=""
        return
    g.pending=""
    if g.mission.consult_index():
        g.sound.cue("card_new")
        g.ui.redraw()
        g.save_game()
    g.feedback(g.mission.INDEX_CARD)
