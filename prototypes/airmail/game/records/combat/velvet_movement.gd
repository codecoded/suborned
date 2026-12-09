extends RefCounted

var cover = preload("res://records/combat/quay_cover.gd").new()
var crew:
    get: return g.fire.crew
var g
var states:Dictionary
var last_parked = false
var opening_sent = false

func setup(city):
    g=city
    cover.setup(g)
    states=cover.states

func reset():
    states.clear()
    last_parked=false
    opening_sent=false
    cover.rebuild()

func posture(id):
    return states.get(id,{}).get("phase","")

func moving(id):
    return posture(id) in ["dash","rise","return"] or (g.mission.velvet.ending=="broken" and id in crew.SetCrew.POSTS)

func move(id, at):
    crew.issued.erase(id)
    return g.people.walk(id,at)

func opening(who=""):
    if opening_sent: return
    for id in ["quay_wing","quay_lookout","quay_captain","bay_lookout"]:
        if not crew.hostile(id) or not g.fire.alive(id): continue
        var target=next_target(id) if who=="" else who
        if target=="" or not g.fire.can_reach(id,target): continue
        crew.stop(id)
        g.fire.draw(id,false)
        g.fire.target_order(id,target)
        states[id]={"phase":"opening","until":g.fire.fighters[id].ready+.26,"beat":.68,"cycles":0}
        opening_sent=true
        return

func next_target(id):
    var candidates=["0","1","2","3"]
    if crew.guard_on_duty: candidates.append("guard")
    var prior=g.fire.fighters[id].order
    if prior in candidates and g.fire.alive(prior) and g.fire.can_reach(id,prior): return prior
    var best=""
    var distance=INF
    for who in candidates:
        if not g.fire.alive(who): continue
        var d=g.location(id).distance_to(g.location(who))
        if d>g.fire.R["pistol-max-m"]+5.: continue
        if not g.fire.can_reach(id,who): d+=9.
        if d<distance:
            distance=d
            best=who
    return best

func set_phase(s,phase,duration):
    s.phase=phase
    s.until=g.fire.clock+duration

func change_spot(id,who,s):
    var slot=cover.choose(id,who,s.get("prop",""))
    if not slot.is_empty() and move(id,slot.foot):
        s.merge(slot,true)
        g.fire.cut_order(id)
        set_phase(s,"dash",4.)
        return
    s.erase("foot")
    s.erase("prop")
    set_phase(s,"open",1.8+s.beat)

func duck(id,s):
    crew.stop(id)
    g.fire.cut_order(id)
    s.cycles+=1
    set_phase(s,"down",.95+s.beat)
    g.people.animate(id,"cover_pin")

func ready_to_shoot(id,who,s):
    if not g.fire.can_reach(id,who): return
    g.fire.draw(id,false)
    g.fire.target_order(id,who)
    if s.phase=="exposed":
        # Each rise remains long enough for acquiring and showing one return shot.
        s.until=maxf(s.until,g.fire.fighters[id].ready+.32)

func phase_step(id,who,s):
    var expired=g.fire.clock>=s.until
    var feet:Vector2=g.location(id)
    match s.phase:
        "opening","react":
            if expired: change_spot(id,who,s)
        "dash","return":
            if feet.distance_to(s.foot)<.43:
                var hit=cover.contact(g.people.nodes[who].position+Vector3.UP*cover.EYE,g.people.nodes[id].position+Vector3.UP*cover.LOW)
                if hit!=null and hit.id==s.prop:
                    duck(id,s)
                    return
            if expired or not g.people.aims.has(id): change_spot(id,who,s)
        "down":
            var delta=g.location(who)-feet
            g.people.nodes[id].rotation.y=atan2(delta.x,delta.y)
            if not expired: return
            if s.peek.distance_to(feet)>.40 and move(id,s.peek):
                set_phase(s,"rise",1.65)
            else:
                set_phase(s,"exposed",1.4+s.beat*.5)
        "rise":
            if feet.distance_to(s.peek)<.42 or not g.people.aims.has(id):
                crew.stop(id)
                set_phase(s,"exposed",1.4+s.beat*.5)
            elif expired: change_spot(id,who,s)
        "exposed":
            if expired:
                g.fire.cut_order(id)
                if s.cycles>=2 or not g.fire.can_reach(id,who):
                    s.cycles=0
                    change_spot(id,who,s)
                elif feet.distance_to(s.foot)>.42 and move(id,s.foot): set_phase(s,"return",1.8)
                else: duck(id,s)
            elif g.fire.fighters[id].order=="": ready_to_shoot(id,who,s)
        "open":
            ready_to_shoot(id,who,s)
            if expired: change_spot(id,who,s)

func advance():
    var parked=g.mission.velvet.deployed
    if parked!=last_parked or states.is_empty():
        cover.rebuild()
        last_parked=parked
    opening()
    for id in crew.SetCrew.POSTS:
        if not crew.hostile(id) or not g.fire.alive(id):
            states.erase(id)
            continue
        var who=next_target(id)
        if who=="":
            states.erase(id)
            if g.fire.fighters[id].order!="": g.fire.cut_order(id)
            if parked: crew.walk_once(id,crew.QUAY_POSITIONS[id])
            continue
        if not states.has(id):
            var rank=crew.SetCrew.POSTS.keys().find(id)
            var beat=fmod((rank+1)*.41,1.)
            states[id]={"phase":"react","until":g.fire.clock+beat*.58,"beat":beat,"cycles":0}
            g.fire.draw(id,false)
        phase_step(id,who,states[id])

func save_positions():
    var result={}
    for id in states:
        var s=states[id]
        if not s.has("foot") or not g.fire.alive(id): continue
        result[id]={"phase":s.phase,"prop":s.prop,"foot":[s.foot.x,s.foot.y],"peek":[s.peek.x,s.peek.y],
            "left":maxf(0.,s.until-g.fire.clock),"cycles":s.cycles,"beat":s.beat}
    return result

func restore_positions(data):
    if data is not Dictionary or g.mission.velvet.phase!="fight": return
    for id in crew.SetCrew.POSTS:
        var item=data.get(id,{})
        if item is not Dictionary or not crew.hostile(id) or not g.fire.alive(id): continue
        var phase=item.get("phase","")
        if phase not in ["down","dash","rise","return","exposed"]: continue
        var slot=item.get("foot")
        var opening_at=item.get("peek")
        if slot is not Array or slot.size()!=2 or opening_at is not Array or opening_at.size()!=2: continue
        var foot=g.L.point(slot)
        var peek=g.L.point(opening_at)
        if not cover.places.any(func(p): return p.id==item.get("prop","") and p.foot.distance_squared_to(foot)<.04): continue
        if not g.nav.clear(peek) or peek.distance_to(foot)>2.3: continue
        var s={"foot":foot,"peek":peek,"prop":item.prop,"cycles":clampi(int(item.get("cycles",0)),0,2),"beat":clampf(float(item.get("beat",0.)),0.,1.)}
        states[id]=s
        opening_sent=true
        g.fire.draw(id,false)
        set_phase(s,phase,clampf(float(item.get("left",0.)),0.,5.))
        if phase=="down":
            crew.stop(id)
            g.people.animate(id,"cover_pin")
        elif phase in ["dash","return","rise"]: move(id,peek if phase=="rise" else foot)
