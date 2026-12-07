extends RefCounted

# Nominal velocities used to bake the planted portions of the four individual strides.
const SPEED = {"walk":1.65, "run":3.8, "step_up":1.33, "step_down":1.42}
const LOOPS = ["idle","walk","walk_armed","aim","run","run_armed","stride_walk","stride_walk_armed",
    "step_up","step_up_armed","step_down","step_down_armed","watch","listen","talk","work_panel","receiver"]
var receiver
var feet = {}
var runners = {}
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
    var kind="step_up" if trip.target>trip.source else "step_down"
    advance(people,id,kind,dt*SPEED[kind],dt,game)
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
            if absf(rise) > span*.12: return "step_up" if rise>0. else "step_down"
    return "run" if runners.get(id,false) else "walk"

func still(people,id,game):
    if not id.is_valid_int():
        people.animate(id,"idle")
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
        people.animate(id,"walk" if distance>.0001 else "idle")
        return
    if not available(id,game): return
    if distance < .0001:
        still(people,id,game)
        return
    feet[id].set_flight(people,id,kind)
    var verb = "stride_walk" if kind=="walk" else kind
    if game.fire.fighters[id].armed: verb += "_armed"
    people.animate(id,verb,clampf(distance/maxf(dt*SPEED[kind],.0001),.20,1.15))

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
    resting.clear()
    held_until.clear()
