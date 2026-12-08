extends RefCounted

const RecordsPick=preload("res://records/records_pick.gd")

func prompt(g,i):
    var floor_level = int(g.people.layers[str(g.active)])
    var lift = g.nav.levels.lifts[i]
    var current = lift.levels.find(floor_level)
    var dst = int(lift.levels[(current+1)%lift.levels.size()])
    return [dst,lift.name+" lift · "+g.nav.levels.TITLES[dst]]

func take_lift(g,i):
    var choice = prompt(g,i)
    if g.move_to(g.nav.levels.sill(i,choice[0]),choice[0],i):
        g.feedback(choice[1])
        return true
    return false

func hover_lift(g):
    var pos=g.get_viewport().get_mouse_position()
    var origin=g.camera.project_ray_origin(pos)
    var ray=g.camera.project_ray_normal(pos)
    var indoors=RecordsPick.target(g,origin,ray)
    if indoors.has("label"):
        g.hover.position=indoors.at+Vector3.UP*.22
        g.hover.text=indoors.label
        g.hover.show()
        return true
    if g.world.records_hall.inside: return false
    var i=g.world.infrastructure.lift_under(g.camera,pos,origin,ray)
    if i<0: return false
    var l=g.nav.levels.lifts[i]
    var current = int(g.people.layers[str(g.active)])
    var h=g.nav.levels.HEIGHT[current if current in l.levels else 0]
    g.hover.position=Vector3(l.at.x,h+2.73,l.at.y)
    g.hover.text=prompt(g,i)[1]
    g.hover.show()
    return true

func click(g,pos):
    var origin=g.camera.project_ray_origin(pos)
    var ray=g.camera.project_ray_normal(pos)
    var interior=RecordsPick.target(g,origin,ray)
    if not interior.is_empty(): return RecordsPick.click(g,interior)
    var lift=g.world.infrastructure.lift_under(g.camera,pos,origin,ray)
    if lift>=0: return take_lift(g,lift)
    var deck=g.world.infrastructure.hit(origin,ray)
    if deck!=null: return g.move_to(deck[0],deck[1])
    var p=g.nav.hit_floor(origin,ray)
    return p!=null and g.move_to(p)

func save(people):
    var journeys={}
    for id in people.trips:
        var t=people.trips[id]
        if t.stage!="riding" and t.stage!="waiting": continue
        var rec={"stage":t.stage,"lift":t.lift,"source":t.source,"target":t.target,"goal":[t.goal.x,t.goal.y]}
        if t.has("progress"): rec.progress=t.progress
        if t.has("next"): rec.next=[t.next[0].x,t.next[0].y,t.next[1]]
        journeys[id]=rec
    return {"layers":people.layers.duplicate(),"goals":people.goal_layers.duplicate(),"cars":people.nav.levels.cabins.duplicate(true),"rides":journeys}

func migrate_quay(transit,heights):
    # Through layout 6, car 3 was Quay. Every subsequent car and stair moved one slot.
    const QUAY = 3
    var migrated=transit.duplicate(true)
    var cars=migrated.get("cars",[])
    var quay_y=null
    if cars.size()>QUAY:
        quay_y=cars[QUAY].y
        cars.remove_at(QUAY)
    var rides=migrated.get("rides",{})
    for id in rides.keys():
        var ride=rides[id]
        var index=int(ride.lift)
        if index>QUAY:
            ride.lift=index-1
        elif index==QUAY:
            var level=int(ride.source)
            var dest=int(ride.target)
            if ride.stage=="riding" and quay_y!=null and absf(quay_y-heights[dest])<absf(quay_y-heights[level]):
                level=dest
            migrated.get_or_add("layers",{})[id]=level
            # Normal goal restoration will walk the party on from the nearer floor.
            rides.erase(id)
    return migrated

func restore_state(p,data):
    var lifts=p.nav.levels
    p.trips.clear()
    for i in lifts.cabins.size():
        var saved=data.get("cars",[])
        var cab=lifts.cabins[i]
        cab.target=clampi(int(saved[i].target),0,lifts.HEIGHT.size()-1) if i<saved.size() else 0
        cab.y=clampf(float(saved[i].y),0.,lifts.HEIGHT[-1]) if i<saved.size() else 0.
        cab.dwell=float(saved[i].dwell) if i<saved.size() else 0.
    for id in p.nodes:
        p.paths[id]=PackedVector2Array()
        p.aims.erase(id)
        p.goal_layers.erase(id)
        p.layers[id]=clampi(int(data.get("layers",{}).get(id,0)),0,lifts.Records.STAFF)

func restore_ride(p,data,id,at,repair_layout=false):
    var all_rides=data.get("rides",{})
    if not all_rides.has(id): return false
    var t=all_rides[id].duplicate(true)
    var levels=p.nav.levels
    if int(t.lift)<0 or int(t.lift)>=levels.lifts.size()+levels.stairs.size(): return false
    t.goal=Vector2(t.goal[0],t.goal[1])
    if t.has("next"): t.next=[Vector2(t.next[0],t.next[1]),int(t.next[2])]
    if repair_layout:
        t.goal=p.nav.restore_walk_point(t.goal,int(t.target))
        if t.has("next"): t.next[0]=p.nav.restore_walk_point(t.next[0],int(t.next[1]))
    p.trips[id]=t
    p.aims[id]=t.next[0] if t.has("next") else t.goal
    p.goal_layers[id]=int(t.next[1] if t.has("next") else t.target)
    var y=levels.floor_y(int(t.source))
    if t.lift>=levels.lifts.size():
        # A rebuilt flight can move sideways. Its saved progress still identifies
        # the exact position between the current landings in either direction.
        var progress=clampf(t.get("progress",0.),0.,1.) if t.stage=="riding" else 0.
        at=levels.sill(t.lift,t.source).lerp(levels.sill(t.lift,t.target),progress)
        var stair=levels.stairs[int(t.lift)-levels.lifts.size()]
        p.nodes[id].position=Vector3(at.x,lerpf(levels.stair_height(stair,t.source),levels.stair_height(stair,t.target),progress)+.025,at.y)
        return true
    if t.stage=="riding": y=levels.cabins[int(t.lift)].y
    if repair_layout:
        var lift=int(t.lift)
        at=levels.lifts[lift].at+levels.seating(id) if t.stage=="riding" else levels.sill(lift,int(t.source))
    p.nodes[id].position=Vector3(at.x,y+.045,at.y)
    return true
