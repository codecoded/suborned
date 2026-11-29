extends Node3D

const L = preload("res://records/office_layout.gd")
const DATA = preload("res://records/civic_shift.json")
const EXTRAS = preload("res://assets/street_extras.glb")
const OUTFITS = ["d2m","d4","cafe_w2","d5c","d6","el1","cafe_w5","d4b"]
const CELL = [preload("res://assets/scout.glb"),preload("res://assets/fixer.glb"),
    preload("res://assets/tech.glb"),preload("res://assets/enforcer.glb")]
const VIEWS = [preload("res://assets/cafe_w3.glb"),preload("res://assets/sh2.glb"),
    preload("res://assets/workers_d5.glb"),preload("res://assets/c1.glb"),preload("res://assets/c6.glb"),preload("res://assets/workers_d5.glb")]
const CIRCUIT = [Vector2(-72.6,-14.6),Vector2(-64.9,-12.6),Vector2(-57,-9.4),Vector2(-47,-13.6),
    Vector2(-34.3,-14.),Vector2(-18.8,-13.8),Vector2(-13,-20),Vector2(-11.6,-28.2),
    Vector2(4,-27.7),Vector2(14,-23.5),Vector2(14.3,-9.6),Vector2(6,1.4),Vector2(-13,2.1),
    Vector2(-19,1.4),Vector2(-34,1.45),Vector2(-49,1.5),Vector2(-61.9,1.35),Vector2(-71,-1.8)]
var stops = []
var nodes = {}
var paths = {}
var replan = {}
var aims = {}
var animations = {}
var clips = {}
var nav
var walkers = []
var batches = []
var accumulator = 0.
var update_clock = 0.
var machine
var traffic
var layers = {}
var goal_layers = {}
var trips = {}

func clear_machine(start: Vector2, proposed: Vector2) -> Vector2:
    if machine == null: return proposed
    var obstacle = machine.nearest(proposed)
    if obstacle == null: return proposed
    var direction = (proposed-start).normalized()
    for sign in [1.,-1.]:
        var side = start+(direction.orthogonal()*sign+direction*.28).normalized()*start.distance_to(proposed)
        if nav.clear(side) and side.distance_squared_to(obstacle)>start.distance_squared_to(obstacle): return side
    return start

func on_ground(id):
    return layers.get(id,0)==0 and (not trips.has(id) or trips[id].stage!="riding")

func place(p,floor_level=0):
    if floor_level>0: return Vector3(p.x,nav.levels.HEIGHT[floor_level]+.025,p.y)
    var level = .095 if nav.rooms.in_cafe(p) else L.floor_height(p)
    return Vector3(p.x,level+.025,p.y)
func point(n): return Vector2(n.position.x,n.position.z)

func setup(layout):
    nav = layout
    for p in CIRCUIT: stops.append(nav.restore_point(p))
    for i in 4:
        create(str(i),CELL[i],L.START[i])
    for i in L.CAST.size():
        var id = L.CAST[i]
        create(id,VIEWS[i],L.ANCHORS[id])
        nodes[id].rotation.y = [-1.3,.2,-1.4,.38,1.45,-.62][i]
    make_crowd()

func create(id,scene,at):
    var n = scene.instantiate()
    add_child(n)
    n.position = place(at)
    nodes[id] = n
    layers[id] = 0
    paths[id] = PackedVector2Array()
    var a = n.find_child("AnimationPlayer",true,false) as AnimationPlayer
    if a:
        animations[id] = a
        var index = {}
        for clip in a.get_animation_list():
            for verb in ["walk","idle"]:
                if String(clip).to_lower().ends_with(verb):
                    index[verb] = clip
                    a.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
        clips[id] = index
        animate(id,"idle")
        if a.is_playing(): a.seek(nodes.size()*.13,true)

func animate(id,verb):
    if clips.has(id) and clips[id].has(verb):
        var a = animations[id]
        if a.current_animation != clips[id][verb]:
            a.play(clips[id][verb],.14)

func walk(id,goal,dst=0,preferred=-1):
    var levels = nav.levels
    if dst>0:
        if not levels.contains(goal,dst): return false
        goal=levels.safe_floor(goal,dst)
    elif not nav.clear(goal): return false
    if trips.has(id) and trips[id].stage=="riding":
        trips[id].next = [goal,dst]
        aims[id]=goal
        goal_layers[id]=dst
        return true
    var src=int(layers[id])
    var at=point(nodes[id])
    var path
    if src==dst:
        path=levels.path(nav,at,goal,src)
        if path.is_empty(): return false
        trips.erase(id)
    else:
        var trip=levels.journey(nav,at,src,goal,dst,preferred)
        if trip.is_empty(): return false
        path=trip.path
        trip.erase("path")
        trips[id]=trip
    paths[id]=path
    aims[id]=goal
    goal_layers[id]=dst
    animate(id,"walk")
    return true

func move_actors(dt):
    var arrived = []
    for id in nav.levels.advance(dt,trips,nodes):
        var trip=trips[id]
        layers[id]=int(trip.target)
        var dst=int(trip.target)
        var sill=nav.levels.sill(trip.lift,dst)
        var next=trip.get("next",[trip.goal,dst])
        trips.erase(id)
        var finish=nav.levels.path(nav,sill,next[0],dst) if dst==int(next[1]) else PackedVector2Array()
        if int(next[1])!=dst:
            # Complete the exit before taking a changed order to another level.
            trips[id]={"stage":"exit","lift":trip.lift,"next":next}
        finish.insert(0,sill)
        paths[id]=finish
        animate(id,"walk")
    for id in nodes:
        var path: PackedVector2Array = paths[id]
        if path.is_empty(): continue
        var actor = nodes[id]
        var at = point(actor)
        var remaining = dt*(3.8 if id.is_valid_int() else 2.55)
        replan[id] = maxf(0.,replan.get(id,0.)-dt)
        while remaining > 0 and not path.is_empty():
            var next = path[0]
            var delta = next-at
            var proposed = at.move_toward(next,remaining)
            var machine_at = machine.nearest(proposed) if machine and layers[id]==0 else null
            if machine_at != null and proposed.distance_squared_to(machine_at) <= at.distance_squared_to(machine_at):
                if replan[id] <= 0.:
                    var alternate = nav.detour(at,path[-1],machine.bots)
                    if not alternate.is_empty(): path = alternate
                    replan[id] = .45
                break
            if delta.length_squared() > .001:
                actor.rotation.y = lerp_angle(actor.rotation.y,atan2(delta.x,delta.y),1.-exp(-15.*dt))
            remaining -= at.distance_to(proposed)
            at = proposed
            if at.distance_squared_to(next)>.00001: break
            path.remove_at(0)
        paths[id] = path
        actor.position = place(at,layers[id])
        if path.is_empty():
            animate(id,"idle")
            if trips.has(id):
                if trips[id].stage=="exit":
                    var next=trips[id].next
                    trips.erase(id)
                    walk(id,next[0],int(next[1]))
                else: trips[id].stage="waiting"
                continue
            aims.erase(id)
            goal_layers.erase(id)
            arrived.append(id)
    return arrived

func make_crowd():
    var scene = EXTRAS.instantiate()
    var mat = ShaderMaterial.new()
    mat.shader = preload("res://records/office_crowd.gdshader")
    mat.set_shader_parameter("poses",preload("res://assets/street_poses.png"))
    mat.set_shader_parameter("wardrobe",preload("res://assets/street_wardrobe.jpg"))
    for i in OUTFITS.size():
        var mm = MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_custom_data = true
        mm.mesh = scene.find_child(OUTFITS[i],true,false).mesh
        mm.instance_count = 6
        mm.custom_aabb = AABB(Vector3(-91,-.25,-49),Vector3(109,28.,56))
        var node = MultiMeshInstance3D.new()
        node.multimesh = mm
        node.material_override = mat
        add_child(node)
        batches.append(mm)
    scene.free()
    # Actual civic employees. Their work/meal/home leg selects the next local doorway.
    for i in 40:
        var person = DATA.data.shift[i*2 % DATA.data.shift.size()]
        var s = i % stops.size()
        var dest = (s+1) % stops.size()
        var lane = Vector2((i%3-1)*.38,((i/3 as int)%3-1)*.36)
        var start = stops[s].lerp(stops[dest],fposmod(i*.618,.93))+lane
        start = nav.restore_point(start)
        walkers.append({"person":person,"at":start,"stop":dest,"lane":lane,"path":nav.route(start,stops[dest]+lane),"blocked":0.,
            "wait":fmod(i*.41,3.2),"yaw":float(i),"pace":1.05+fmod(i*.183,.44)})

func update_crowd(dt,clock):
    accumulator += dt
    if accumulator < .0666667: return
    var step = minf(accumulator,.22)
    accumulator = 0
    update_clock += step
    for i in walkers.size():
        var w = walkers[i]
        var path: PackedVector2Array = w.path
        var walking = false
        if w.wait > 0:
            w.wait -= step
        elif not path.is_empty():
            var aim = path[0]
            var dir = aim-w.at
            if dir.length() > .015: w.yaw = atan2(dir.x,dir.y)
            var proposed = w.at.move_toward(aim,w.pace*step)
            var clear = clear_machine(w.at,proposed) if not traffic or traffic.entering(w.at,proposed) else w.at
            if clear.distance_squared_to(proposed)>.00001:
                w.blocked += step
                if w.blocked>.75 and machine and machine.nearest(proposed)!=null:
                    var alternate = nav.detour(w.at,path[-1],machine.bots)
                    if not alternate.is_empty(): path = alternate
                    w.blocked = 0.
            else: w.blocked = 0.
            w.at = clear
            if w.at.distance_to(aim) < .02: path.remove_at(0)
            walking = true
        else:
            var minute = fposmod(17*60+24+clock*.35,1440)
            var task = "home"
            for stop in w.person.stops:
                if stop["from"] <= minute: task = stop.doing
            var advance = -1 if task in ["home","meal"] else 1
            w.stop = posmod(w.stop+advance,stops.size())
            path = nav.route(w.at,stops[w.stop]+w.lane)
            w.wait = fmod(i*.297+float(w.stop),4.6)
        w.path = path
        var mm = batches[i%8]
        var slot = floori(i/8.)
        mm.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,w.yaw),place(w.at)))
        var frame = fposmod(update_clock*(11. if walking else 4.)+i,16.)+(0. if walking else 16.)
        mm.set_instance_custom_data(slot,Color(frame/64.,0.,0.,1.))
    # Porters and commuters use the same outer aisles as the cell. One spare slot per outfit.
    for i in batches.size():
        var level = 1 if i<5 else 2
        var rect = nav.levels.decks[level-1]
        var span = (rect.size.x if level==1 else rect.size.y)-3.8
        var t = fposmod(update_clock*(.85+i*.046)+i*7.7,span*2.)
        var s = pingpong(t,span)+1.9
        var p = nav.levels.spine(rect.position+(Vector2(s,0) if level==1 else Vector2(0,s)),level)
        var heading = (PI*.5 if level==1 else 0.)+(PI if t>span else 0.)
        batches[i].set_instance_transform(5,Transform3D(Basis(Vector3.UP,heading),place(p,level)))
        batches[i].set_instance_custom_data(5,Color(fposmod(update_clock*10.+i,16.)/64.,0.,0.,1.))
