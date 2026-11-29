extends Node3D

const L = preload("res://records/office_layout.gd")
const DATA = preload("res://records/civic_shift.json")
const EXTRAS = preload("res://assets/street_extras.glb")
const OUTFITS = ["d2m","d4","cafe_w2","d5c","d6","el1","cafe_w5","d4b"]
const CELL = [preload("res://assets/scout.glb"),preload("res://assets/fixer.glb"),
    preload("res://assets/tech.glb"),preload("res://assets/enforcer.glb")]
const VIEWS = [preload("res://assets/cafe_w3.glb"),preload("res://assets/sh2.glb"),
    preload("res://assets/workers_d5.glb"),preload("res://assets/c1.glb"),preload("res://assets/c6.glb"),preload("res://assets/workers_d5.glb")]
const STOPS = [Vector2(-9.4,5.9),Vector2(-6.6,8.8),Vector2(6.7,8.6),Vector2(10.1,3.3),
    Vector2(11.8,-4.6),Vector2(15.35,-18.5),Vector2(10.35,-27.5),Vector2(-11.,-27.5),
    Vector2(-14.2,-16.5),Vector2(-14.1,-4.6),Vector2(-7.7,-.5),Vector2(-6.4,2.2)]
var nodes = {}
var paths = {}
var aims = {}
var animations = {}
var clips = {}
var nav
var walkers = []
var batches = []
var accumulator = 0.
var update_clock = 0.
var machine

func clear_machine(start: Vector2, proposed: Vector2) -> Vector2:
    if machine == null or proposed.distance_squared_to(machine.at) >= .47: return proposed
    var offset = proposed-machine.at
    if offset.length_squared() < .001: offset = Vector2.RIGHT
    var side = machine.at+offset.normalized()*.71
    var step = start.move_toward(side,start.distance_to(proposed))
    return step if nav.clear(step) else start

func place(p): return Vector3(p.x,L.floor_height(p)+.025,p.y)
func point(n): return Vector2(n.position.x,n.position.z)

func setup(layout):
    nav = layout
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

func walk(id,goal):
    var path = nav.route(point(nodes[id]),goal)
    if path.is_empty(): return false
    paths[id] = path
    aims[id] = goal
    animate(id,"walk")
    return true

func move_actors(dt):
    var arrived = []
    for id in nodes:
        var path: PackedVector2Array = paths[id]
        if path.is_empty(): continue
        var actor = nodes[id]
        var at = point(actor)
        var remaining = dt*(3.8 if id.is_valid_int() else 2.55)
        while remaining > 0 and not path.is_empty():
            var next = path[0]
            var delta = next-at
            if delta.length() > .03:
                actor.rotation.y = lerp_angle(actor.rotation.y,atan2(delta.x,delta.y),1.-exp(-15.*dt))
            var dist = delta.length()
            if dist > remaining:
                at = at.move_toward(next,remaining)
                break
            at = next
            remaining -= dist
            path.remove_at(0)
        paths[id] = path
        actor.position = place(clear_machine(point(actor),at))
        if path.is_empty():
            animate(id,"idle")
            aims.erase(id)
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
        mm.instance_count = 5
        mm.custom_aabb = AABB(Vector3(-23,-.25,-31),Vector3(49,3.9,46))
        var node = MultiMeshInstance3D.new()
        node.multimesh = mm
        node.material_override = mat
        add_child(node)
        batches.append(mm)
    scene.free()
    # Actual civic employees. Their work/meal/home leg selects the next local doorway.
    for i in 40:
        var person = DATA.data.shift[i*2 % DATA.data.shift.size()]
        var s = i % STOPS.size()
        var dest = (s+1) % STOPS.size()
        var lane = Vector2((i%3-1)*.38,((i/3 as int)%3-1)*.36)
        var start = STOPS[s].lerp(STOPS[dest],fposmod(i*.618,.93))+lane
        if not nav.clear(start): start = STOPS[s]
        walkers.append({"person":person,"at":start,"stop":dest,"lane":lane,"path":nav.route(start,STOPS[dest]+lane),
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
            w.at = clear_machine(w.at,w.at.move_toward(aim,w.pace*step))
            if w.at.distance_to(aim) < .02: path.remove_at(0)
            walking = true
        else:
            var minute = fposmod(17*60+24+clock*.35,1440)
            var task = "home"
            for stop in w.person.stops:
                if stop["from"] <= minute: task = stop.doing
            var advance = -1 if task in ["home","meal"] else 1
            w.stop = posmod(w.stop+advance,STOPS.size())
            path = nav.route(w.at,STOPS[w.stop]+w.lane)
            w.wait = fmod(i*.297+float(w.stop),4.6)
        w.path = path
        var mm = batches[i%8]
        var slot = floori(i/8.)
        mm.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,w.yaw),place(w.at)))
        var frame = fposmod(update_clock*(11. if walking else 4.)+i,16.)+(0. if walking else 16.)
        mm.set_instance_custom_data(slot,Color(frame/64.,0.,0.,1.))
