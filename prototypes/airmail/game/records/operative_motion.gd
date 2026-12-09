extends RefCounted

# Nominal velocities used to bake the planted portions of the four individual strides.
const GAITS = preload("res://records/cell_gaits.json")
const STRIDES = ["stride_walk","run","step_up","step_down"]
const LOOPS = ["idle","walk","walk_armed","aim","run","run_armed","stride_walk","stride_walk_armed",
    "step_up","step_up_armed","step_down","step_down_armed","watch","listen","talk","work_panel","receiver","cover_pin"]
var receiver
var feet = {}
var runners = {}
var velocity = {}
var next_phase = {}
var resting = {}
var held_until = {}
var clock = 0.

func fit(id,actor):
    if id=="0":
        receiver=preload("res://records/scout_receiver.gd").new()
        receiver.attach(actor)
    var modifier=preload("res://records/stair_feet.gd").new()
    modifier.active=false
    modifier.actor=actor
    actor.find_children("*","Skeleton3D",true,false).filter(func(r): return r.find_bone("Hips")>=0)[0].add_child(modifier)
    feet[id]=modifier

func stride_on_flight(people,id,game,dt):
    var trip=people.trips.get(id,{})
    if not id.is_valid_int() or trip.get("stage")!="riding" or trip.lift<people.nav.levels.lifts.size(): return false
    var stair=people.nav.levels.stairs[trip.lift-people.nav.levels.lifts.size()]
    var kind="step_up" if trip.source==int(stair.a.level) else "step_down"
    if stair.get("threshold",false): kind="walk"
    advance(people,id,kind,dt*reference_speed(id,kind),dt,game)
    return true

func index(player):
    var clips = {}
    for key in player.get_animation_list():
        var verb = String(key).get_file().to_lower()
        if verb == "reset": continue
        clips[verb] = key
        player.get_animation(key).loop_mode = Animation.LOOP_LINEAR if verb in LOOPS else Animation.LOOP_NONE
    return clips

func order(id, start, path):
    if not id.is_valid_int(): return
    var length = 0.
    var previous = start
    for next in path:
        length += previous.distance_to(next)
        previous = next
        if length >= 5.5: break
    held_until.erase(id)
    runners[id] = length >= 5.5
    resting.erase(id)

func gait(people,id,at,next):
    if people.on_ground(id):
        var probe = at.move_toward(next,.30)
        var span = at.distance_to(probe)
        if span > .004:
            var rise = people.place(probe).y-people.place(at).y
            if absf(rise) > span*.12:
                var kind="step_up" if rise>0. else "step_down"
                var shoe=feet[id]
                if shoe.active or not shoe.section(people,id).is_empty(): return kind
    return "run" if runners.get(id,false) else "walk"

func reference_speed(id,kind):
    if kind=="walk": return GAITS.data.operatives[int(id)].get("walk_speed",GAITS.data.walk_speed)
    if kind=="run": return GAITS.data.operatives[int(id)].run_speed
    if kind in ["step_up","step_down"]:
        var tread=feet[id].going() if feet.has(id) and feet[id].active else GAITS.data.stairs.tread
        return 2.*tread/float(GAITS.data.operatives[int(id)][kind])
    return 0.

func travel(id,kind,at,path,dt):
    if not id.is_valid_int(): return (3.85 if kind=="run" else 2.55)*dt
    var top=reference_speed(id,kind)
    if kind not in ["walk","run"]:
        velocity[id]=top
        return top*dt
    var acceleration=float(GAITS.data.operatives[int(id)].acceleration)
    if kind=="walk": acceleration*=.78
    var previous=float(velocity.get(id,0.))
    var braking=acceleration*1.30
    if path.size()<=4 and at.distance_squared_to(path[-1])<2.25:
        var left=0.
        var last=at
        for point in path:
            left+=last.distance_to(point)
            last=point
        top=minf(top,sqrt(2.*braking*left))
    var rate=acceleration if top>previous else braking
    var current=move_toward(previous,top,rate*dt)
    velocity[id]=current
    return .5*(previous+current)*dt

func transition_phase(id,before,verb,player):
    if not id.is_valid_int(): return -1.
    var from_stride=before.trim_suffix("_armed") in STRIDES
    var to_stride=verb.trim_suffix("_armed") in STRIDES
    if from_stride:
        var phase=fposmod(player.current_animation_position/maxf(player.current_animation_length,.001),1.)
        if to_stride: return phase
        # Restart on the foot that was about to accept weight when this actor stopped.
        var offset=fposmod(float(GAITS.data.operatives[int(id)].entry_phase),.5)
        next_phase[id]=offset+(.5 if phase>=.25 and phase<.75 else 0.)
    if to_stride: return next_phase.get(id,GAITS.data.operatives[int(id)].entry_phase)
    return -1.

func still(people,id,game):
    velocity.erase(id)
    if not id.is_valid_int():
        if game.fire.crew.movement.posture(id)=="down": people.animate(id,"cover_pin")
        else: people.animate(id,"idle")
        return
    feet[id].active=false
    if not available(id,game): return
    var fighter = game.fire.fighters[id]
    people.animate(id,"aim" if fighter.armed else resting.get(id,"idle"))

func available(id,game):
    if not game.fire.alive(id) or held_until.get(id,0.)>clock: return false
    var f = game.fire.fighters.get(id,{})
    if f.is_empty(): return true
    var combat = game.fire.clock
    return combat >= maxf(maxf(f.draw_end,f.flash_end),f.holster_end)

func advance(people,id,kind,distance,dt,game):
    if not id.is_valid_int():
        if kind=="run" and distance>.001:
            var verb="run_armed" if game.fire.fighters.get(id,{}).get("armed",false) else "run"
            people.animate(id,verb,clampf(distance/maxf(.001,dt*3.5),.50,1.28))
        else: people.animate(id,"walk" if distance>.0001 else "idle")
        return
    if not available(id,game): return
    if distance<=0. or dt<=0.:
        if dt>0.: still(people,id,game)
        return
    if kind=="run" and distance<dt*2.05: kind="walk"
    feet[id].set_flight(people,id,kind)
    var verb = "stride_walk" if kind=="walk" else kind
    if game.fire.fighters[id].armed: verb += "_armed"
    if feet[id].active:
        # Navigation owns distance, including stops, saves and changed orders.
        # Sample the same tread phase for both equipment variants on each frame.
        if id=="0" and receiver.visible: receiver.held(false)
        var player=people.animations[id]
        var key=people.clips[id][verb]
        if player.current_animation!=key:
            player.play(key,0.)
        player.speed_scale=0.
        player.seek(feet[id].phase*player.get_animation(key).length,true)
        return
    people.animate(id,verb,clampf(distance/maxf(dt*reference_speed(id,kind),.0001),.20,1.25))

func activity(people,id,verb):
    if verb=="idle": resting.erase(id)
    else: resting[id]=verb
    if held_until.get(id,0.)<=clock: people.animate(id,verb)

func one_shot(people,id,verb,seconds):
    if not people.clips.get(id,{}).has(verb): return
    held_until[id]=clock+seconds
    people.animate(id,verb,1.,true)

func tick(people,dt,game):
    clock+=dt
    for id in held_until.keys():
        if held_until[id]>clock: continue
        held_until.erase(id)
        if people.paths[id].is_empty(): still(people,id,game)

func interaction(people,agent,verb):
    var id=str(agent)
    if verb=="take" and agent==3: one_shot(people,id,"take_charge",.92)
    elif agent==1 and verb in ["pressure","front","driver_help"]: one_shot(people,id,"persuade",1.12)
    elif verb in ["tray","return","direct","correct","relay","escort","front","driver_help"]:
        one_shot(people,id,"pass_item",.82)

func clear():
    if receiver: receiver.held(false)
    for modifier in feet.values(): modifier.active=false
    runners.clear()
    velocity.clear()
    next_phase.clear()
    resting.clear()
    held_until.clear()
