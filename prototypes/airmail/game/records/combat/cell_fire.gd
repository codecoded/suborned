extends RefCounted

const RULES=preload("res://records/cell_rules.json")
var R=RULES.data
const HOLD=.40
const CIVILIAN_HOLD=.85
var targets=preload("res://records/combat/targets.gd").new()
var crew=preload("res://records/combat/velvet_street.gd").new()
var effects=preload("res://records/combat/presentation.gd").new()
var g
var fighters={}
var health={}
var recover={}
var clock=0.
var last_shot=-1000.
var last_cell_shot=-1000.
var shots=0
var alert=0
var trail=0
var discharges={}
var next_scatter=0.
var report_at=Vector2.INF

func setup(city):
    g=city
    targets.setup(g)
    effects.setup(g)
    for id in ["0","1","2","3","guard"]+targets.POSTS.keys():
        var role="guard" if id=="guard" else ("rival" if id in targets.POSTS else str(g.L.CREW[int(id)]).to_lower())
        var weapon="carbine" if role=="enforcer" else "pistol"
        fighters[id]={"role":role,"weapon":weapon,"armed":false,"manual":false,"order":"","ready":0.,
            "draw_end":0.,"holster_end":0.,"flash_end":0.,"lower":0.,"last_hit":-1000.,
            "misses":0,"seed":1467+fighters.size()*7919,"waiting":false}
        health[id]=int(R["health-"+("rival" if role=="rival" else ("enforcer" if role=="enforcer" else "op"))])
        effects.register_actor(id,g.people.nodes[id])
        if not id.is_valid_int(): effects.fit_rival(id)
    for id in g.L.CAST: health[id]=contact_health(id)
    crew.setup(g)

func contact_health(id): return int(R["health-guard" if id=="guard" else "health-civilian"])

func report_cost():
    var increase=int(R["gunfire-trail"]) if clock-last_cell_shot>R["line-lapse-s"] else 0
    return "Alert %d · Trail +%d"%[maxi(alert,R["gunfire-alert"]),increase]

func selected():
    var ids=[]
    for i in 4:
        var id=str(i)
        if (i==g.active or g.all_selected) and alive(id): ids.append(id)
    return ids

func alive(id): return health.get(id,1)>0

func available(id):
    if id=="" or id=="councillor" or id.is_valid_int(): return false
    if id in targets.POSTS and not crew.hostile(id): return false
    if targets.camera_id(id):
        var panel=id.trim_prefix("eye_")
        return panel in g.world.streets.lamps and not g.mission.held.get(panel,false)
    return id in health and alive(id)

func civilian(id): return id in g.L.CAST and id!="councillor"

func cut_order(id):
    if not fighters.has(id): return
    var f=fighters[id]
    f.order=""
    f.waiting=false
    f.lower=clock+R["auto-holster-s"]

func stow(id):
    var f=fighters[id]
    cut_order(id)
    if not f.armed: return
    f.armed=false
    f.manual=false
    f.draw_end=0.
    f.flash_end=0.
    f.holster_end=clock+R["holster-ticks"]*.1
    var clip=g.people.clips[id].get("holster")
    if clip==null:
        effects.equip(id,false)
    elif id.is_valid_int() and not g.people.aims.has(id):
        # Let a stationary hand return from the belt after the prop is put away.
        # A new movement order releases this presentation hold immediately.
        var duration=g.people.animations[id].get_animation(clip).length
        g.people.motion.one_shot(g.people,id,"holster",duration)
    else:
        g.people.animate(id,"holster")

func draw(id,manual):
    var f=fighters[id]
    f.manual=f.manual or manual
    if f.armed: return
    f.armed=true
    f.draw_end=clock+R["draw-ticks"]*.1
    f.holster_end=0.
    f.lower=f.draw_end+R["auto-holster-s"]
    effects.equip(id,true)
    g.people.animate(id,"draw" if g.people.clips[id].has("draw") else "aim")

func button_text():
    var ids=selected()
    if ids.any(func(id): return fighters[id].order!=""): return "Cease fire  [X]"
    if ids.any(func(id): return fighters[id].armed): return "Holster  [X]"
    return "Draw  [X]"

func action():
    if g.orbit.modal_open(g) or selected().is_empty(): return
    var ids=selected()
    var text=button_text()
    if text.begins_with("Cease"):
        for id in ids: cut_order(id)
        g.feedback("Cease fire.")
    elif text.begins_with("Holster"):
        for id in ids: stow(id)
        g.feedback("Weapons away.")
    else:
        for id in ids: draw(id,true)
        g.feedback("Weapons drawn. Tap a lookout or camera to fire. %s." % report_cost())
    g.ui.redraw()
    g.save_game()

func can_reach(id,target):
    var start=g.people.nodes[id].position+Vector3.UP*1.22
    var end=targets.subject(g,target,start)
    return start.distance_to(end)<=R[fighters[id].weapon+"-max-m"] and targets.clear_line(start,end) and crew.movement.cover.contact(start,end)==null

func cover_impact(id,target):
    var state=crew.movement.states.get(target,{})
    if not state.has("prop") or not id.is_valid_int() or crew.movement.posture(target)!="down": return null
    var start=g.people.nodes[id].position+Vector3.UP*1.22
    var end=targets.subject(g,target,start)
    if start.distance_to(end)>R[fighters[id].weapon+"-max-m"]: return null
    var hit=crew.movement.cover.contact(start,end)
    if hit!=null and hit.id==state.prop and targets.clear_line(start,hit.point.move_toward(start,.06)): return hit
    return null

func target_order(id,target):
    var f=fighters[id]
    if f.order!=target:
        f.misses=0
        f.waiting=false
        f.ready=maxf(f.ready,maxf(clock,f.draw_end)+R["aim-new-ticks"]*.1)
    f.order=target

func issue(target):
    if not available(target):
        if target=="councillor": g.feedback("Popovic is under the cell’s protection.")
        return false
    var ids=selected().filter(func(id): return not g.people.trips.has(id) and not g.world.rail.tickets.has(id))
    var drawn=ids.filter(func(id): return fighters[id].armed)
    if not drawn.is_empty(): ids=drawn
    var ordered=false
    for id in ids:
        if not can_reach(id,target) and cover_impact(id,target)==null: continue
        if not ordered: g.cancel_talk()
        g.observations.cancel(int(id))
        g.people.paths[id]=PackedVector2Array()
        g.people.aims.erase(id)
        draw(id,false)
        target_order(id,target)
        if ids.size()>1: fighters[id].ready+=.115*int(id)
        crew.challenged_order(id,target)
        ordered=true
    if ordered:
        g.ui.redraw()
        g.feedback("Fire order · "+targets.name_for(g,target)+". X to cease.")
        g.save_game()
    else: g.feedback("No clear shot. Move a selected agent into range.")
    return ordered

func roll(id,target,distance):
    var f=fighters[id]
    var chance=R["aim-"+f.role]
    if distance<=R["point-blank-m"]: chance+=R["sheet-range-point"]
    elif distance>R[f.weapon+"-eff-m"]: chance+=R["sheet-range-long"]
    chance=clampi(chance,R["sheet-min"],R["sheet-max"])
    f.seed=(1664525*int(f.seed)+1013904223)&0xffffffff
    var hit=float(f.seed)/4294967296.*100.<chance or (f.role!="rival" and f.misses>=R["sheet-streak-misses"] and chance>=R["sheet-streak-floor"])
    f.misses=0 if hit else f.misses+1
    if target.is_valid_int() and clock-fighters[target].last_hit<R["sheet-intake-ticks"]*.1: return false
    return hit

func fallen(id):
    g.people.motion.held_until.erase(id)
    g.people.motion.resting.erase(id)
    g.sound.cue("down_body",g.people.nodes[id].position)
    for who in fighters:
        if fighters[who].order==id: cut_order(who)
    g.people.paths[id]=PackedVector2Array()
    g.people.aims.erase(id)
    g.people.trips.erase(id)
    if fighters.has(id):
        cut_order(id)
        fighters[id].armed=false
        effects.equip(id,false)
    if targets.markers.has(id): targets.markers[id].hide()
    if g.people.clips[id].has("down"):
        g.people.animate(id,"down")
    else:
        g.people.nodes[id].rotation.z=PI*.46
        g.people.animations[id].pause()
    if id in g.L.CAST: recover[id]=clock+g.mission.SHIFT
    var name=g.L.CREW[int(id)] if id.is_valid_int() else targets.name_for(g,id)
    g.mission.remember(name+" is down.")
    if id==g.speaker or id==g.pending or id==str(g.active): g.cancel_talk()
    if id==str(g.active):
        for i in 4:
            if alive(str(i)):
                g.active=i
                break
    if g.mission.phase=="escort" and id==str(int(g.mission.escort)):
        g.mission.escort_down(g.active)
    if wiped(): g.mission.remember("The cell is incapacitated. Start a new shift from the journal.")

func wiped(): return not (alive("0") or alive("1") or alive("2") or alive("3"))

func shoot(id,target,obstacle=null):
    var f=fighters[id]
    var at=targets.subject(g,target,g.people.nodes[id].global_position)
    var hit=obstacle==null and (targets.camera_id(target) or roll(id,target,g.people.nodes[id].position.distance_to(at)))
    if (id.is_valid_int() and clock-last_cell_shot>R["line-lapse-s"]) or clock-last_shot>R["line-lapse-s"]:
        if id.is_valid_int(): trail+=int(R["gunfire-trail"])
        alert=maxi(alert,R["gunfire-alert"])
        g.mission.remember("Gunfire reported. Alert %d · trail %d."%[alert,trail])
    if id.is_valid_int(): last_cell_shot=clock
    crew.shot(id,target)
    last_shot=clock
    shots+=1
    discharges[id]=int(discharges.get(id,0))+1
    f.flash_end=clock+.32
    f.ready=clock+R[f.weapon+"-every-ticks"]*.1
    g.people.animate(id,"fire",1.,true)
    var contact=effects.show_shot(g,id,target,at,hit,"rival" if f.role=="rival" else f.weapon,obstacle)
    var impact="hit_metal" if targets.camera_id(target) else "hit_body"
    g.sound.cue(("hit_metal" if obstacle.surface=="metal" else "miss") if obstacle!=null else (impact if hit else "miss"),contact)
    if hit:
        if targets.camera_id(target):
            g.mission.held[target.trim_prefix("eye_")]=true
            g.mission.remember(targets.name_for(g,target)+" is out. Its operator has a gunfire report.")
        else:
            health[target]=maxi(0,health[target]-int(R[f.weapon+"-damage"]))
            if fighters.has(target): fighters[target].last_hit=clock
            if not alive(target): fallen(target)
            elif target.is_valid_int(): g.people.motion.one_shot(g.people,target,"hit",.27)
    if clock>=next_scatter:
        report_at=g.people.point(g.people.nodes[id])
        g.world.traffic.report_at=report_at
        g.world.traffic.report_left=6.
        g.people.scatter(report_at,R["crowd-scatter-m"],R["crowd-startle-ticks"]*.1)
        next_scatter=clock+R["line-lapse-s"]
    g.ui.redraw()

func update_fighter(id,dt):
    var f=fighters[id]
    if not alive(id): return
    if f.armed and id in targets.POSTS and not crew.hostile(id): stow(id)
    if not f.armed:
        if f.holster_end>0. and clock>=f.holster_end:
            f.holster_end=0.
            effects.equip(id,false)
            if not g.people.aims.has(id): g.people.motion.still(g.people,id,g)
        return
    var phase=crew.movement.posture(id)
    if crew.hostile(id) and phase in ["down","dash","rise","return"]:
        if phase=="down": g.people.animate(id,"cover_pin")
        return
    var target=f.order
    if target!="" and not (alive(target) if target.is_valid_int() else available(target)):
        cut_order(id)
        target=""
    if target!="":
        var delta=targets.subject(g,target,g.people.nodes[id].global_position)-g.people.nodes[id].position
        g.people.nodes[id].rotation.y=lerp_angle(g.people.nodes[id].rotation.y,atan2(delta.x,delta.z),1.-exp(-18.*dt))
        if clock>=f.ready:
            var obstacle=cover_impact(id,target)
            if obstacle==null and not can_reach(id,target):
                f.waiting=true
                f.ready=clock+.2
            elif f.waiting:
                f.waiting=false
                f.ready=clock+R["aim-new-ticks"]*.1
            else: shoot(id,target,obstacle)
    elif not f.manual and clock>=maxf(f.lower,last_shot+R["line-lapse-s"]+R["auto-holster-s"]):
        stow(id)
        g.ui.redraw()
        return
    if clock>=maxf(f.draw_end,f.flash_end) and alive(id):
        if not id.is_valid_int() and not g.people.aims.has(id): g.people.animate(id,"aim")
        elif not g.people.aims.has(id): g.people.motion.still(g.people,id,g)

func advance(dt):
    clock+=dt
    crew.advance(dt)
    effects.advance(dt)
    for id in fighters: update_fighter(id,dt)
    effects.paint()
    for id in recover.keys():
        if clock<recover[id]: continue
        health[id]=contact_health(id)
        recover.erase(id)
        g.people.nodes[id].rotation.z=0.
        g.people.animations[id].stop()
        g.people.animate(id,"idle")
        g.last_goals.erase(id)

func state():
    var armed=[]
    for id in fighters:
        if fighters[id].armed and id.is_valid_int(): armed.append(id)
    var waits={}
    for id in recover: waits[id]=maxf(0.,recover[id]-clock)
    var seeds={}
    for id in fighters: seeds[id]=[fighters[id].seed,fighters[id].misses]
    return {"health":health.duplicate(),"armed":armed,"recover":waits,"trail":trail,"alert":alert,"rolls":seeds,
        "cover":crew.movement.save_positions(),"report_at":[report_at.x,report_at.y] if report_at.is_finite() else [],
        "since_cell_shot":clock-last_cell_shot,"since_shot":clock-last_shot}

func restore(data):
    effects.clear()
    if typeof(data)!=TYPE_DICTIONARY: data={}
    alert=clampi(int(data.get("alert",0)),0,9)
    trail=maxi(0,int(data.get("trail",0)))
    last_cell_shot=clock-maxf(0.,float(data.get("since_cell_shot",1000.)))
    last_shot=clock-maxf(0.,float(data.get("since_shot",1000.)))
    next_scatter=clock
    for id in health:
        var role=fighters[id].role if fighters.has(id) else ""
        var maximum=int(R["health-"+("op" if role in ["scout","fixer","tech"] else role)]) if role!="" else contact_health(id)
        health[id]=clampi(int(data.get("health",{}).get(id,maximum)),0,maximum)
        var body=g.people.nodes[id]
        body.rotation.z=0.
        if fighters.has(id):
            var f=fighters[id]
            f.armed=false
            f.manual=false
            f.holster_end=0.
            f.ready=0.
            f.flash_end=0.
            f.draw_end=0.
            var rolls=data.get("rolls",{}).get(id,[1467+fighters.keys().find(id)*7919,0])
            f.seed=int(rolls[0])
            f.misses=int(rolls[1])
            cut_order(id)
            effects.equip(id,false)
        if targets.markers.has(id): targets.markers[id].visible=alive(id)
        g.people.animations[id].stop()
        if not alive(id):
            if g.people.clips[id].has("down"):
                g.people.animate(id,"down")
                var a=g.people.animations[id]
                a.seek(a.current_animation_length,true)
                a.pause()
            else: body.rotation.z=PI*.46
            g.people.paths[id]=PackedVector2Array()
            g.people.aims.erase(id)
            if id in g.L.CAST: recover[id]=clock+float(data.get("recover",{}).get(id,g.mission.SHIFT))
        else:
            recover.erase(id)
            g.people.animate(id,"walk" if g.people.aims.has(id) else "idle")
            if id in data.get("armed",[]) and id.is_valid_int(): draw(id,true)
    crew.restore()
    crew.movement.restore_positions(data.get("cover",{}))
    var point=data.get("report_at",[])
    report_at=g.L.point(point) if point is Array and point.size()==2 else Vector2.INF
    g.world.traffic.report_at=report_at
    g.world.traffic.report_left=maxf(0.,6.-(clock-last_shot)) if report_at.is_finite() else 0.
    g.people.crowd_alarm.restore(g.people,report_at,clock-last_shot,R["crowd-scatter-m"])
