extends Node3D

const L = preload("res://records/office_layout.gd")
const DATA = preload("res://records/civic_shift.json")
const EXTRAS = preload("res://assets/street_extras.glb")
const OUTFITS = ["d2m","d4","cafe_w2","d5c","d6","el1","cafe_w5","d4b"]
const CELL = [preload("res://assets/scout.glb"),preload("res://assets/fixer.glb"),
    preload("res://assets/tech.glb"),preload("res://assets/enforcer.glb")]
const VIEWS = [preload("res://assets/cafe_w3.glb"),preload("res://assets/sh2.glb"),
    preload("res://assets/workers_d5.glb"),preload("res://assets/c1.glb"),preload("res://assets/c6.glb"),preload("res://assets/workers_d5.glb")]
const QUAY = [Vector2(-69,1.2),Vector2(-53.,1.25),Vector2(-46.,-4.2),Vector2(-48.,-10.5),
    Vector2(-62.,-10.3),Vector2(-68.,-6.3)]
const GROUND_COUNT = 64
const DECK_COUNT = 16
const STEP = 1./15.
var circuits = []
var deck_headings = []
var deck_routes = []
var district_crowds=preload("res://records/harbour_residents.gd").new()
var nodes = {}
var paths = {}
var replan = {}
var aims = {}
var formation = {}
var motion = preload("res://records/operative_motion.gd").new()
var animations = {}
var clips = {}
var nav
var walkers = []
var lives = preload("res://records/resident_lives.gd").new()
var crowd_alarm = preload("res://records/crowd_alarm.gd").new()
var pavement = preload("res://records/pedestrian_space.gd").new()
var speakers = preload("res://records/handover_speakers.gd").new()
var batches = []
var accumulator = 0.
var update_clock = 0.
var machine
var traffic
var layers = {}
var goal_layers = {}
var trips = {}

func on_ground(id):
    return layers.get(id,0)==0 and (not trips.has(id) or trips[id].stage!="riding")

func place(p,floor_level=0):
    if floor_level>0: return Vector3(p.x,nav.levels.floor_y(floor_level)+.025,p.y)
    var level = .095 if nav.rooms.in_cafe(p) else L.floor_height(p)
    return Vector3(p.x,level+.025,p.y)
func point(n): return Vector2(n.position.x,n.position.z)

func listening_partner(role):
    return speakers.position_for(self,role)

func records_circuit():
    var kerbs={}
    for c in L.HARBOUR.data.crossings:
        if c.road=="orbit-walk":
            var centre=L.point(c.at)
            var offset=Vector2.RIGHT*(c.span*.5+3.)
            kerbs[c.passage]=[centre-offset,centre+offset]
    return [Vector2(-72.6,-14.6),Vector2(-64.9,-12.6),Vector2(-57,-9.4),Vector2(-47,-13.6),
        kerbs.dispatch[0],kerbs.dispatch[1],Vector2(-11.6,-28.2),Vector2(4,-27.7),Vector2(14,-23.5),
        Vector2(15.,-9.1),Vector2(6,1.4),Vector2(-10.5,-2.),Vector2(-11.4,-9.1),
        kerbs.records[1],kerbs.records[0],Vector2(-49,1.5),Vector2(-61.9,1.35),Vector2(-71,-1.8)]

func setup(layout):
    lives.setup(layout,DATA.data)
    crowd_alarm.setup(layout)
    nav = layout
    for route in [records_circuit(),QUAY]:
        var lanes=[]
        for lane in 3:
            var points=PackedVector2Array()
            for p in route: points.append(nav.restore_point(p+Vector2(lane-1,(lane+1)%3-1)*.51))
            lanes.append(points)
        circuits.append(lanes)
    for i in 4:
        create(str(i),CELL[i],nav.restore_point(L.START[i]))
    for i in L.CAST.size():
        var id = L.CAST[i]
        create(id,VIEWS[i],L.ANCHORS[id])
        nodes[id].rotation.y = [-1.3,.2,-1.4,.38,1.45,-.62][i]
    make_crowd()

func create(id,scene,at):
    var n = scene.instantiate()
    add_child(n)
    n.position = place(nav.restore_point(at))
    nodes[id] = n
    layers[id] = 0
    paths[id] = PackedVector2Array()
    var a = n.find_child("AnimationPlayer",true,false) as AnimationPlayer
    if a:
        animations[id] = a
        clips[id] = motion.index(a)
        if id.is_valid_int(): motion.fit(id,n)
        animate(id,"idle")
        if a.is_playing(): a.seek(nodes.size()*.13,true)

func animate(id,verb,rate=1.,restart=false):
    if not clips.get(id,{}).has(verb): return
    if id=="0" and motion.receiver.visible!=(verb=="receiver"): motion.receiver.held(verb=="receiver")
    var a: AnimationPlayer = animations[id]
    var key = clips[id][verb]
    if a.current_animation==key and not restart:
        a.speed_scale=rate
        return
    var before=String(a.current_animation).get_file()
    var phase=motion.transition_phase(id,before,verb,a)
    a.speed_scale=rate
    if restart and a.current_animation==key: a.seek(0.,true)
    else:
        a.play(key,.035 if restart else .11)
        if phase>=0.: a.seek(phase*a.get_animation(key).length,true)

func nearby_actors(id, at, level):
    var close=[]
    for other in nodes:
        if other==id or layers[other]!=level or not nodes[other].visible or trips.has(other): continue
        var p=point(nodes[other])
        if at.distance_squared_to(p)<16.: close.append([p,.29])
    return close

func update_cast_feet():
    for id in nodes:
        if on_ground(id) and nodes[id].visible: pavement.set_foot(id,point(nodes[id]))
        else: pavement.remove(id)

func bodies_near(id, at):
    var others=pavement.neighbours(id,at,1.75)
    if machine:
        for bot in machine.robot_zones.get(machine.key(at),[]):
            others.append([bot.at,bot.radius+.08])
    return others

func free_destination(id, goal, level):
    # The Tech needs to reach the cabinet handles. If another operative stands
    # there, keep the work position and let the pavement ask them to step aside.
    if id=="2" and level==0 and goal.is_equal_approx(nav.controls.cabinet): return goal
    var occupied=nearby_actors(id,goal,level)
    for i in range(0,17):
        var p=goal if i==0 else goal+Vector2.RIGHT.rotated((i-1)%8*PI*.25)*(.73 if i<=8 else 1.15)
        if i>0 and level==0 and nav.rooms.at_room(goal)!=nav.rooms.at_room(p): continue
        if nav.levels.walk.clear(p,level) and not occupied.any(func(o): return p.distance_squared_to(o[0])<.59*.59):
            return p
    return goal

func can_spawn(at,claimed):
    return nav.clear(at) and (not traffic or traffic.space.pedestrian_step(at,at)) and not claimed.any(func(p): return p.distance_squared_to(at)<.58*.58)

func safe_spawn(at,claimed=[]):
    if can_spawn(at,claimed): return at
    var centre=nav.restore_point(at)
    for ring in 24:
        for i in (1 if ring==0 else ring*8):
            var p=centre+Vector2.RIGHT.rotated(TAU*i/maxi(1,ring*8))*ring*.30
            if can_spawn(p,claimed): return p
    return centre

func walk(id,goal,dst=0,preferred=-1,centre=null):
    var levels = nav.levels
    if dst == 0 and id.is_valid_int() and not nav.reading_admitted and nav.past_wicket(goal):
        if int(layers[id])<4 and (not on_ground(id) or not nav.past_wicket(point(nodes[id]))): return false
    if dst>0:
        if not levels.contains(goal,dst): return false
        goal=levels.safe_floor(goal,dst)
    elif not nav.clear(goal): return false
    if not trips.has(id) and (dst==0 or dst>=4): goal=free_destination(id,goal,dst)
    if trips.has(id) and trips[id].stage=="riding":
        trips[id].next = [goal,dst]
        aims[id]=goal
        goal_layers[id]=dst
        return true
    var src=int(layers[id])
    var at=point(nodes[id])
    var path=levels.path(nav,at,goal,src) if src==dst else PackedVector2Array()
    if path.is_empty():
        var trip=levels.journey(nav,at,src,goal,dst,preferred)
        if trip.is_empty(): return false
        path=trip.path
        trip.erase("path")
        trips[id]=trip
    else: trips.erase(id)
    paths[id]=path
    if centre==null: formation.erase(id)
    else: formation[id]=centre
    aims[id]=goal
    goal_layers[id]=dst
    motion.order(id,at,path)
    if not id.is_valid_int(): animate(id,"walk")
    return true

func follow_escort(id):
    if trips.has(id): return
    var anchor = point(nodes[id])
    if anchor.distance_squared_to(nav.ANCHORS.car) < 5.75: anchor = nav.ANCHORS.car
    var level = int(layers[id])
    if layers.councillor == level and anchor.distance_to(point(nodes.councillor)) <= 1.5: return
    if not aims.has("councillor") or aims.councillor.distance_to(anchor) > 1.1 or goal_layers.get("councillor",0) != level:
        walk("councillor",anchor,level)

func yield_if_idle(id,game,dt):
    if not id.is_valid_int() or not on_ground(id) or not game.fire.alive(id): return
    if id==str(game.active) and (game.speaker!="" or game.pending!=""): return
    if game.fire.fighters[id].armed or not pavement.requests.has(id): return
    var actor=nodes[id]
    var at=point(actor)
    var p=pavement.step_aside(self,id,at,update_clock,minf(.20,dt*1.5))
    if at==p:
        motion.still(self,id,game)
        return
    actor.position=place(p)
    actor.rotation.y=lerp_angle(actor.rotation.y,atan2(p.x-at.x,p.y-at.y),1.-exp(-15.*dt))
    motion.advance(self,id,"walk",at.distance_to(p),dt,game)
    pavement.set_foot(id,p)

func move_actors(dt,game):
    motion.tick(self,dt,game)
    nav.rooms.entry.advance(dt,self)
    var arrived = []
    update_cast_feet()
    for id in nav.levels.advance(dt,trips,nodes,motion.GAITS.data):
        var trip=trips[id]
        layers[id]=int(trip.target)
        var dst=int(trip.target)
        var sill=nav.levels.sill(trip.lift,dst)
        var next=trip.get("next",[trip.goal,dst])
        trips.erase(id)
        var finish=nav.levels.path(nav,sill,next[0],dst) if dst==int(next[1]) else PackedVector2Array()
        if int(next[1])!=dst or (trip.has("next") and finish.is_empty()):
            # Complete the exit before taking a changed order to another level.
            trips[id]={"stage":"exit","lift":trip.lift,"next":next}
        finish.insert(0,sill)
        paths[id]=finish
    for id in nodes:
        var path: PackedVector2Array = paths[id]
        if path.is_empty():
            if motion.stride_on_flight(self,id,game,dt): continue
            motion.velocity.erase(id)
            if id in speakers.SLOTS and game.speaker != id and game.fire.alive(id):
                speakers.face_colleague(self,id,dt)
            yield_if_idle(id,game,dt)
            continue
        var actor = nodes[id]
        var at = point(actor)
        var kind=motion.gait(self,id,at,path[0]) if id.is_valid_int() else ("run" if game.fire.crew.movement.moving(id) else "walk")
        var remaining=motion.travel(id,kind,at,path,dt)
        var start=at
        var ground=on_ground(id)
        var shares_sill=trips.has(id) and at.distance_to(path[-1])<1.8
        var neighbours=bodies_near(id,at) if ground and not shares_sill else []
        replan[id] = maxf(0.,replan.get(id,0.)-dt)
        while not path.is_empty():
            var next = path[0]
            var delta = next-at
            if delta.length_squared()<.00000001:
                path.remove_at(0)
                continue
            if remaining<=0.: break
            var proposed = at.move_toward(next,remaining)
            if ground:
                if id.is_valid_int() and not nav.reading_admitted and nav.past_wicket(proposed) and not nav.past_wicket(at):
                    path.clear()
                    trips.erase(id)
                    break
                if not nav.levels.walk.fixtures.open_span(at,proposed) or not nav.rooms.entry.pass_step(self,id,at,proposed,game): break
                var machine_at = machine.nearest(proposed) if machine else null
                var robot_blocks = machine_at!=null and proposed.distance_squared_to(machine_at)<=at.distance_squared_to(machine_at)
                var car_blocks = traffic and not traffic.space.pedestrian_step(at,proposed)
                if robot_blocks or car_blocks or pavement.hits(at,proposed,neighbours):
                    if not trips.has(id) and formation.has(id) and at.distance_to(formation[id])<1.32 and nav.rooms.at_room(at)==nav.rooms.at_room(formation[id]):
                        path.clear()
                        break
                    if not car_blocks: pavement.request_room(id,at,at.direction_to(next),update_clock)
                    if not car_blocks and not shares_sill:
                        var passed=pavement.slide(self,at,next,remaining,neighbours)
                        if passed!=at:
                            actor.rotation.y=lerp_angle(actor.rotation.y,atan2(passed.x-at.x,passed.y-at.y),1.-exp(-15.*dt))
                            at=passed
                    if replan[id]<=0.:
                        # A cell member can run between two crowded exits in seconds.
                        # Survey both approaches so a new route still sees the blockage just left.
                        var lookahead=9. if id.is_valid_int() else 3.5
                        var obstacles=pavement.neighbours(id,at,lookahead)
                        if car_blocks: obstacles.append_array(traffic.nearby_bodies(at))
                        if machine:
                            for bot in machine.bots:
                                if at.distance_squared_to(bot.at)<maxf(25.,lookahead*lookahead): obstacles.append([bot.at,bot.radius])
                        var goal=free_destination(id,path[-1] if trips.has(id) else aims.get(id,path[-1]),0)
                        var alternate=nav.avoid(at,goal,obstacles,.35)
                        if not alternate.is_empty(): path=alternate
                        replan[id]=.62
                    break
                if traffic and not traffic.signal_allows(at,proposed):
                    break
            if delta.length_squared() > .001:
                actor.rotation.y = lerp_angle(actor.rotation.y,atan2(delta.x,delta.y),1.-exp(-15.*dt))
            remaining -= at.distance_to(proposed)
            at = proposed
            if at.distance_squared_to(next)>.00001: break
            path.remove_at(0)
        paths[id] = path
        actor.position = place(at,layers[id])
        if ground: pavement.set_foot(id,at)
        if not path.is_empty(): motion.advance(self,id,kind,start.distance_to(at),dt,game)
        if path.is_empty():
            motion.still(self,id,game)
            if trips.has(id):
                if trips[id].stage=="exit":
                    var next=trips[id].next
                    trips.erase(id)
                    walk(id,next[0],int(next[1]))
                else: trips[id].stage="waiting"
                continue
            aims.erase(id)
            formation.erase(id)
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
        mm.instance_count = (GROUND_COUNT+DECK_COUNT)/OUTFITS.size() as int
        mm.custom_aabb = AABB(Vector3(-100,-1,-54),Vector3(190,32,104))
        var node = MultiMeshInstance3D.new()
        node.multimesh = mm
        node.material_override = mat
        add_child(node)
        batches.append(mm)
    scene.free()
    update_cast_feet()
    speakers.prepare(self)
    for i in GROUND_COUNT:
        var person=lives.street_person(i,speakers.residents)
        var role = speakers.SLOTS.find_key(i)
        var circuit = PackedVector2Array(speakers.POSTS[role]) if role != null else circuits[0 if i<48 else 1][i%3]
        var index=i%circuit.size()
        var dest = 0 if role != null else (index+1)%circuit.size()
        var base=lives.places.origin(lives.Places.site_for(person.work,"work"),person.id.hash())
        var start=circuit[0] if role!=null else (base if base!=null else circuit[index])
        var path = PackedVector2Array()
        var destination = point(nodes[role]) if role != null else circuit[dest]
        var direction=start.direction_to(destination)
        var yaw=atan2(direction.x,direction.y)
        walkers.append({"person":person,"circuit":circuit,"at":start,"prev":start,"stop":dest,"path":path,"blocked":0.,
            "wait":0.,"yaw":yaw,"facing":yaw,"stride":fposmod(i*.618,1.),"covered":0.,
            "outfit":lives.Streets.outfit(i),"round":lives.Streets.phase(person),"blend":0.,"pace":1.13+fmod(i*.183,.49)})
        if role != null:
            walkers[i].speaks_to = role
            nodes[role].rotation.y = yaw + PI
    lives.bind(walkers)
    for w in walkers:
        if w.has("speaks_to"): continue
        lives.begin(self,w,true)
        if not w.has("life_goal"):
            w.at=safe_spawn(w.at,pavement.neighbours(-1,w.at,3.).map(func(body):return body[0]))
            w.prev=w.at
            pavement.set_foot(lives.slots[w.person.id],w.at)
    for i in DECK_COUNT: lives.decks.append(lives.claim("platform-","skywalk"))
    district_crowds.build(self,mat,batches,nav)
    for pair in [[Vector2(-92,-12),Vector2(-60,-24),1],[Vector2(-81,-8),Vector2(-21,1),2]]:
        var line=Curve2D.new()
        var a=nav.levels.walk.nearest(pair[0],pair[2])
        var b=nav.levels.walk.nearest(pair[1],pair[2])
        line.add_point(a)
        for p in nav.levels.upper_path(a,b,pair[2]): line.add_point(p)
        deck_routes.append(line)
    deck_headings.resize(DECK_COUNT)
    deck_headings.fill(0.)
    update_crowd(0.,0.)

func scatter(at,radius,seconds):
    crowd_alarm.hear(self,at,radius,seconds)

func step_walker(w,i,clock):
    w.prev=w.at
    w.covered=0.
    if lives.home_step(self,w,i): return
    var sheltering=crowd_alarm.prepare(self,w,i)
    var aside=speakers.duty_aside(self,w,pavement.step_aside(self,i,w.at,update_clock,w.pace*STEP))
    if aside!=w.at:
        w.covered=w.at.distance_to(aside)
        w.yaw=atan2(aside.x-w.at.x,aside.y-w.at.y)
        w.stride+=w.covered/(crowd_alarm.RUN_STRIDE if w.has("flee_until") else 1.35)
        w.at=aside
        pavement.set_foot(i,aside)
        w["resume"]=true
        return
    if sheltering: return
    if not w.has("speaks_to") and not w.has("flee_until"): lives.check_shift(self,w)
    if w.get("resume",false):
        w.path=nav.route(w.at,w.get("escape_to",w.get("life_goal",w.circuit[w.stop])))
        w.erase("resume")
    if w.wait>0. and (not w.has("speaks_to") or speakers.at_speaking_post(self,w)):
        w.wait-=STEP
        w.walk_speed=0.
        if w.has("speaks_to") and not w.has("flee_until"):
            var towards = point(nodes[w.speaks_to])-w.at
            w.yaw = atan2(towards.x,towards.y)
            w.conversing=true
        return
    var path: PackedVector2Array=w.path
    if path.is_empty():
        if w.has("speaks_to"):
            speakers.at_work(self,w,clock)
            return
        lives.tick(self,w)
        return
    w.conversing=false
    var speed=crowd_alarm.pace(w,i)
    if not w.has("flee_until") and not w.has("speaks_to"):
        if path.size()==1: speed=minf(speed,.42+w.at.distance_to(path[0])*1.3)
        w.walk_speed=move_toward(w.get("walk_speed",0.),speed,2.8*STEP)
        speed=w.walk_speed
    var remaining=speed*STEP
    while remaining>.0001 and not path.is_empty():
        var aim=path[0]
        var proposed=w.at.move_toward(aim,remaining)
        var neighbours=bodies_near(i,w.at)
        var vehicle=traffic and not traffic.space.pedestrian_step(w.at,proposed)
        if traffic and not traffic.signal_allows(w.at,proposed): break
        if vehicle or pavement.hits(w.at,proposed,neighbours):
            # Hold a planted pose while someone passes. A sideways step followed
            # by a step back used to count as progress and reset the detour timer.
            w.blocked+=STEP
            if w.blocked>.45+float(i%4)*.06:
                var obstacles=pavement.neighbours(i,w.at,3.)
                if machine:
                    for bot in machine.bots:
                        if w.at.distance_squared_to(bot.at)<16.: obstacles.append([bot.at,bot.radius])
                if vehicle: obstacles.append_array(traffic.nearby_bodies(w.at))
                var alternate=nav.avoid(w.at,path[-1],obstacles,.34)
                if not alternate.is_empty(): path=alternate
                elif not vehicle: pavement.request_room(i,w.at,w.at.direction_to(aim),update_clock,walkers)
                w.blocked=0.
            break
        else: w.blocked=0.
        if not nav.levels.walk.fixtures.open_span(w.at,proposed): break
        var moved=w.at.distance_to(proposed)
        w.covered+=moved
        w.at=proposed
        pavement.set_foot(i,proposed)
        remaining-=moved
        if w.at.distance_squared_to(aim)>.00001: break
        path.remove_at(0)
    w.path=path
    if not w.has("speaks_to") and not w.has("flee_until"):
        w.stall=0. if w.covered>.025 else w.get("stall",0.)+STEP
        if w.stall>4. and not path.is_empty() and not (traffic and not traffic.signal_allows(w.at,w.at.move_toward(path[0],.14))):
            lives.begin(self,w)
    var direction=w.at-w.prev
    if direction.length_squared()>.00001: w.yaw=atan2(direction.x,direction.y)
    w.stride+=w.covered/(crowd_alarm.RUN_STRIDE if w.has("flee_until") else 1.35)

func advance_walkers(dt,clock):
    lives.time(self,clock)
    var elapsed=minf(dt,.25)
    accumulator+=elapsed
    update_clock+=elapsed
    while accumulator>=STEP:
        for i in walkers.size(): step_walker(walkers[i],i,clock)
        accumulator-=STEP
func update_crowd(dt,clock):
    var eye=get_viewport().get_camera_3d()
    if eye: district_crowds.advance(clock,eye.position,nav,false,machine,traffic)
    var elapsed=minf(dt,.25)
    var alpha=accumulator/STEP
    var turn=1.-exp(-9.*elapsed)
    for i in walkers.size():
        var w=walkers[i]
        var p=w.prev.lerp(w.at,alpha)
        w.facing=lerp_angle(w.facing,w.yaw,turn)
        w.blend=move_toward(w.blend,1. if w.covered>.003 else 0.,elapsed*4.6)
        var mm=batches[w.outfit]
        var slot=floori(float(i)/OUTFITS.size())
        if lives.households.has(w.person.id):
            mm.set_instance_transform(slot,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
            continue
        mm.set_instance_transform(slot,Transform3D(Basis(Vector3.UP,w.facing),place(p)))
        var idle=17.+12.*fposmod(update_clock/8.8+i*.618,1.)
        mm.set_instance_custom_data(slot,crowd_alarm.sample(w,alpha,elapsed,idle))
    lives.paint_gallery(self,dt,clock,turn)
