extends RefCounted

const Promenade=preload("res://records/promenade_walkers.gd")
var flow=Promenade.new()
var travel={}
var saved={}

func state():
    var result=saved.duplicate(true)
    for id in travel:
        var leg=travel[id]
        result[id]=[leg.s,leg.back,leg.rest,leg.at.x,leg.at.y]
    return result

func restore(data):
    flow.reset()
    travel.clear()
    saved=data.duplicate(true) if data is Dictionary else {}

func start(person,clock,curve,i,nav,level):
    var length=curve.get_baked_length()
    var pace=.97+i*.027
    var trip=length/pace
    var pause=5.+posmod(person.id.hash(),12)
    var phase=fposmod(clock+i*11.76,2.*(trip+pause))
    var back=phase>=trip+pause
    if back: phase-=trip+pause
    var s=length-minf(length,phase*pace) if back else minf(length,phase*pace)
    var rest=trip+pause-phase if phase>=trip else 0.
    var at=curve.sample_baked(s)
    var row=saved.get(person.id,[])
    if row is Array and row.size()==5:
        s=clampf(row[0],0.,length)
        back=bool(row[1]); rest=clampf(row[2],0.,pause)
        at=Vector2(row[3],row[4])
        var centre=curve.sample_baked(s)
        if not at.is_finite() or at.distance_squared_to(centre)>1.5 or not nav.levels.walk.clear(at,level): at=centre
    return {"s":s,"back":back,"rest":rest,"at":at,"pace":pace,"pause":pause,"stride":s}

func paint(people,lives,dt,clock,turn):
    flow.sample(dt)
    for i in people.DECK_COUNT:
        var level=1 if i%8<5 else 2
        var curve=people.deck_routes[level-1]
        var span=curve.get_baked_length()
        if span<.001: continue
        var person=lives.decks[i]
        if not travel.has(person.id): travel[person.id]=start(person,clock,curve,i,people.nav,level)
        var leg=travel[person.id]
        var target=0. if leg.back else span
        var visible=lives.present_at(person,leg.rest>0.)
        var previous=leg.at
        flow.put(person.id,level,previous,visible)
        if leg.rest>0.:
            leg.rest=maxf(0.,leg.rest-dt)
            if leg.rest<=0.: leg.back=not leg.back
        elif absf(target-leg.s)<.003:
            var fronts=["West gallery","Exchange balcony"] if level==1 else ["Café overlook","Quay overlook"]
            if visible: lives.local_stop(person,fronts[int(not leg.back)])
            leg.rest=leg.pause
        elif visible:
            var foot=flow.follow(person.id,level,curve,leg.s,target,-1. if leg.back else 1.,leg.pace,dt,false,people.nav)
            leg.s=foot[0]; leg.at=foot[1]; leg.stride+=foot[2]
        else:
            leg.s=move_toward(leg.s,target,leg.pace*dt)
            leg.at=curve.sample_baked(leg.s)
        var direction=leg.at-previous
        var moving=direction.length_squared()>.0000001
        if moving or dt==0.:
            if not moving:
                direction=(curve.sample_baked(minf(span,leg.s+.2))-curve.sample_baked(maxf(0.,leg.s-.2)))*(-1. if leg.back else 1.)
            var heading=atan2(direction.x,direction.y)
            people.deck_headings[i]=lerp_angle(people.deck_headings[i],heading,turn) if dt>0. else heading
        lives.remote_at[person.id]=Vector3(leg.at.x,level,leg.at.y)
        var mesh=people.batches[i%people.OUTFITS.size()]
        var slot=floori(float(people.GROUND_COUNT+i)/people.OUTFITS.size())
        if not visible:
            mesh.set_instance_transform(slot,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
            continue
        var seed=person.id.hash()
        var bscale=Vector3(.96+posmod(seed>>4,9)*.01,.95+posmod(seed>>8,11)*.01,.96+posmod(seed>>4,9)*.01)
        mesh.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,people.deck_headings[i]).scaled(bscale),people.place(leg.at,level)))
        mesh.set_instance_custom_data(slot,Color(fposmod(leg.stride/people.crowd_alarm.walk_stride(i%people.OUTFITS.size()),1.)*.25,.32,float(moving),(posmod(seed,15)+.5)/16.))
