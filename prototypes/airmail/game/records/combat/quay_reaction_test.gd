extends RefCounted

func run(t):
    var g=t.g
    t.reset()
    var crew=g.fire.crew
    var saved=g.snapshot()
    crew.quay_start()
    if not t.until(func():return g.mission.velvet.challenged,"Wheelman reaches the quay before the street exchange"): return
    var prior_shots=g.fire.shots
    g.mission.act("car","call_bluff",1)
    var down_at={}
    var exposed={}
    var running={}
    var sprinting={}
    var sheltered=false
    var sheltered_save={}
    var peak=0
    for frame in 270:
        g.advance(.05)
        var count=0
        for i in g.people.walkers.size():
            var w=g.people.walkers[i]
            if w.has("flee_until") and w.covered/g.people.STEP>3.:
                running[i]=true
                count+=1
        peak=maxi(peak,count)
        for id in crew.movement.states:
            var state=crew.movement.states[id]
            if state.phase=="dash" and g.people.animations[id].current_animation==g.people.clips[id].run_armed:
                sprinting[id]=true
            if state.phase=="exposed" and down_at.has(id): exposed[id]=true
            if state.phase!="down": continue
            down_at[id]=state.prop
            if sheltered or g.fire.cover_impact("1",id)==null: continue
            var hit=g.fire.cover_impact("1",id)
            var health=g.fire.health[id]
            g.fire.shoot("1",id,hit)
            sheltered=health==g.fire.health[id] and hit.id==state.prop and hit.surface in ["stone","metal"]
            sheltered_save=JSON.parse_string(JSON.stringify(g.snapshot()))
    t.expect(g.fire.shots>prior_shots+2 and exposed.size()>=2 and sprinting.size()>=2,
        "Rivals visibly run to shelter, come back into view and exchange fire")
    var props={}
    for prop in down_at.values(): props[prop]=true
    t.expect(props.size()>=2 and sheltered,"Separate street fixtures intercept a round on their visible surface")
    t.expect(peak>=5 and running.size()<g.people.walkers.size(),"Nearby residents sprint while other streets carry on")
    if not sheltered_save.is_empty():
        g.apply_snapshot(sheltered_save)
        var resumed=false
        for id in sheltered_save.combat.cover:
            var state=sheltered_save.combat.cover[id]
            if state.phase=="down" and crew.movement.posture(id)=="down":
                resumed=g.people.animations[id].current_animation==g.people.clips[id].cover_pin
                if resumed: break
        t.expect(resumed,"Reloading the firefight preserves a crouched rival at the same cover")
    g.mission.velvet.finish(g.mission,"broken")
    for i in 250: g.advance(.05)
    t.expect(not g.people.walkers.any(func(w):return w.has("flee_until")),"The street returns to its routines after the last report")
    print("FOUNTAIN QUAY REACTIONS · simultaneous civilian sprints ",peak," · rival cover ",down_at," · returned to fire ",exposed.keys())
    g.apply_snapshot(saved)
