extends RefCounted

const SetCrew = preload("res://records/combat/velvet_set.gd")
const CAR_START = Vector2(-35.5,6.65)
const BOARD = Vector2(-49.5,3.85)
const TICKET_CORNER = Vector2(-55.9,-2.3)
const PHONE = Vector2(11.5,-29.)
const CAR_SPEED = 4.5
const ARRIVE = 14.
const EXIT = 59.
const READ_DISTANCE = 16.
const QUAY_POSITIONS = {"quay_lookout":Vector2(-56.5,-4.),"bay_lookout":Vector2(-45.5,-1.8),
    "quay_captain":Vector2(-50.6,.9),"quay_wing":Vector2(-47.4,-2.1)}
const DECIDE_EVERY = .35
var g
var sedan = Node3D.new()
var remaining = 0.
var issued = {}
var guard_on_duty = false
var street_demo = "--quay-firefight" in OS.get_cmdline_user_args()
var demo_answered = false
var movement = preload("res://records/combat/velvet_movement.gd").new()

func setup(city):
    g=city
    var traffic=g.world.traffic
    traffic.drive_quay_car=advance_car
    sedan.name="Velvet Set wheelman's saloon"
    g.world.add_child(sedan)
    traffic.parked_sedan(sedan,Vector3.ZERO,-PI*.5,1)
    # Both tiers share the existing two-surface Atom saloon, glazing and body atlas.
    var ink=traffic.paints[2].duplicate()
    ink.set_shader_parameter("lacquer",Vector4(.19,.075,.22,1.))
    for body in sedan.get_children():
        for surface in body.mesh.get_surface_count():
            if body.get_surface_override_material(surface)!=traffic.glass:
                body.set_surface_override_material(surface,ink)
    var driver=MeshInstance3D.new()
    driver.mesh=preload("res://records/combat/quay_wheelman.res")
    var suit=g.people.nodes.quay_lookout.find_children("*","MeshInstance3D",true,false)[0]
    driver.material_override=suit.get_active_material(0)
    driver.rotation.y=-PI*.5
    driver.position=Basis(Vector3.UP,-PI*.5)*Vector3(-.36,-.32,.23)
    driver.visibility_range_end=33.
    driver.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    sedan.add_child(driver)
    movement.setup(g)
    restore()

func present(id):
    var s=g.mission.velvet
    if id not in SetCrew.POSTS: return true
    return id not in s.withdrawn and (id not in SetCrew.PASSENGERS or s.deployed)

func quay_start():
    var m=g.mission
    m.act("driver","direct",1)
    m.arrived("councillor")
    m.act("councillor","escort",1)
    var positions={"0":Vector2(-58.2,.2),"1":Vector2(-55.6,1.),"2":Vector2(-56.8,-.6),"3":Vector2(-54.1,-.4),"councillor":Vector2(-56.,-.65)}
    var claimed=[]
    for id in g.people.nodes:
        if id not in positions and g.people.nodes[id].visible and g.people.on_ground(id): claimed.append(g.location(id))
    for id in positions:
        var at=g.people.safe_spawn(positions[id],claimed)
        claimed.append(at)
        g.people.nodes[id].position=g.people.place(at)
        g.people.nodes[id].rotation.y=1.5
    g.active=1
    g.all_selected=true
    g.follow=false
    g.focus=Vector2(-52.6,2.5)
    g.camera_height=.05
    g.yaw=deg_to_rad(-24.)
    g.pitch=deg_to_rad(20.)
    g.dist=17.5
    if street_demo:
        g.focus=Vector2(-53.6,.7)
        g.yaw=deg_to_rad(35.)
        g.pitch=deg_to_rad(24.)
        g.dist=16.8
        demo_answered=false
    g.orbit.survey_bias=0.
    m.remember("Popovic has the original. Your driver filed a carbon for the fare. Meet the pickup at Fountain Quay.")

func hostile(id):
    return id in SetCrew.POSTS and present(id) and g.mission.velvet.active() and not (id=="quay_lookout" and g.mission.velvet.bought_off)

func place_car():
    var s=g.mission.velvet
    var at=CAR_START+Vector2.LEFT*s.distance
    sedan.position=Vector3(at.x,-.145,at.y)
    sedan.visible=s.phase!="gone"
    var traffic=g.world.traffic
    traffic.quay_saloon_at=at if sedan.visible else Vector2.INF
    movement.cover.move_saloon(at,sedan.visible,s.deployed and s.phase in ["posted","fight"])

func restore():
    remaining=0.
    issued.clear()
    var s=g.mission.velvet
    guard_on_duty=s.called_guard and not s.guard_threatened and not g.mission.targets.has("guard") and not reached("guard",g.L.ANCHORS.guard)
    place_car()
    movement.reset()
    for id in SetCrew.POSTS:
        var body=g.people.nodes[id]
        body.visible=present(id)
        if not body.visible: stop(id)
        if id in ["quay_lookout","bay_lookout"] and g.mission.velvet.phase=="watching":
            var watch=g.L.ANCHORS.car if id=="quay_lookout" else g.L.ANCHORS.driver
            var dir=watch-g.location(id)
            body.rotation.y=atan2(dir.x,dir.y)
        g.fire.targets.markers[id].visible=body.visible and g.fire.alive(id)
    g.world.traffic.index_vehicles()

func stop(id):
    g.people.paths[id]=PackedVector2Array()
    g.people.aims.erase(id)
    g.people.formation.erase(id)
    issued.erase(id)

func walk_once(id,to):
    if not g.fire.alive(id) or issued.get(id)==to: return
    if g.people.walk(id,g.nav.restore_point(to)): issued[id]=to

func reached(id,to,tolerance=1.6):
    return g.people.on_ground(id) and g.location(id).distance_to(to)<=tolerance

func deploy():
    var s=g.mission.velvet
    s.deployed=true
    if s.phase=="inbound": s.phase="posted"
    var claimed=[]
    for key in g.people.nodes:
        if g.people.nodes[key].visible and g.people.on_ground(key): claimed.append(g.location(key))
    for i in SetCrew.PASSENGERS.size():
        var id=SetCrew.PASSENGERS[i]
        var at=g.people.safe_spawn(BOARD+Vector2(i*1.25-.65,0.),claimed)
        claimed.append(at)
        g.people.nodes[id].position=g.people.place(at)
        g.people.nodes[id].show()
        walk_once(id,SetCrew.POSTS[id])
    if hostile("bay_lookout"): walk_once("bay_lookout",QUAY_POSITIONS.bay_lookout)
    g.sound.cue("rivals_coming",sedan.position)
    g.mission.remember("The violet saloon stopped alongside your car. Two passengers stepped out. Dispatch can still change their pickup.")

func advance_car(dt):
    var s=g.mission.velvet
    if s.phase=="leaving" and s.deployed:
        for id in SetCrew.PASSENGERS:
            if present(id) and g.fire.alive(id): return
    var target=EXIT if s.phase=="leaving" else ARRIVE
    if s.distance>=target or s.phase not in ["inbound","fight","leaving"]: return
    var next=move_toward(s.distance,target,CAR_SPEED*dt)
    var traffic=g.world.traffic
    var current=Transform2D(PI*.5,CAR_START+Vector2.LEFT*s.distance)
    var after=Transform2D(PI*.5,CAR_START+Vector2.LEFT*next)
    if not traffic.space.vehicle_step(current,after,traffic.stock.Sedan): return
    s.distance=next
    if next==target:
        if s.phase=="leaving": s.phase="gone"
        else: deploy()
    place_car()

func witness(id,feet):
    if not hostile(id) or not g.fire.alive(id): return false
    var body=g.people.nodes[id]
    var delta=feet-body.global_position
    var facing=Vector2(sin(body.rotation.y),cos(body.rotation.y))
    return delta.length_squared()<=READ_DISTANCE*READ_DISTANCE and facing.dot(Vector2(delta.x,delta.z).normalized())>=.24 and g.fire.targets.sees_person(body.global_position+Vector3.UP*1.55,feet)

func saw_passenger():
    if g.mission.phase!="escort" or not g.people.on_ground("councillor"): return false
    var p:Vector3=g.people.nodes.councillor.global_position
    for id in ["quay_lookout","bay_lookout"]:
        if witness(id,p): return true
    return false

func quay_watch_round():
    const id="quay_lookout"
    if g.mission.velvet.bought_off or not g.fire.alive(id): return
    if g.pending==id or g.speaker==id:
        if g.people.aims.has(id):
            stop(id)
            g.people.animate(id,"idle")
        return
    if g.people.aims.has(id): return
    # From the clock corner he can see the pickup. He comes back along the
    # ticket hall to check the arrivals side. The mission clock survives saves.
    var time=fposmod(g.mission.clock,24.)
    var post=TICKET_CORNER if time>=5. and time<17. else SetCrew.POSTS[id]
    if not reached(id,post,.65):
        walk_once(id,post)
        return
    var towards=g.L.ANCHORS.car-g.location(id)
    var actor=g.people.nodes[id]
    actor.rotation.y=lerp_angle(actor.rotation.y,atan2(towards.x,towards.y),.65)

func check_tip():
    var m=g.mission
    var cause=""
    if m.carbon_filed: cause="fare"
    elif m.heard_from.get("driver")=="porter" and witness("bay_lookout",g.people.nodes.driver.position): cause="dispatch"
    elif saw_passenger(): cause="sighting"
    if cause!="":
        m.velvet.call_car(m,cause)

func relay_order():
    var m=g.mission
    var s=m.velvet
    if s.relay=="": return
    if not g.fire.alive("porter") or (s.relay=="requested" and not g.fire.alive("clerk")):
        s.relay=""
        issued.erase("porter")
        m.remember("The dispatch call went unanswered. The signed receipt is still an option at the car.")
        return
    # His primary Handover delivery finishes first. The clerk never moves the
    # wheelman directly; the porter must reach the loading doors' working phone.
    if m.targets.has("porter"): return
    if s.relay=="requested":
        s.relay="walking"
        m.remember("The porter took the clerk’s call and is heading for the loading doors’ private line.")
    if not reached("porter",PHONE,.95):
        walk_once("porter",PHONE)
        return
    g.people.animate("porter","talk")
    g.sound.cue("cafe_bell",g.people.nodes.porter.position)
    m.mark_changed("porter")
    s.finish(m,"diverted")

func retreat():
    var s=g.mission.velvet
    for id in SetCrew.POSTS:
        if not present(id) or not g.fire.alive(id): continue
        if g.fire.fighters[id].armed or g.fire.fighters[id].order!="": g.fire.stow(id)
        var to=BOARD if id in SetCrew.PASSENGERS else (Vector2(-73.,-5.) if id=="quay_lookout" else Vector2(14.,-28.))
        if reached(id,to,2.):
            if id in SetCrew.PASSENGERS:
                s.withdrawn.append(id)
                g.people.nodes[id].hide()
            stop(id)
        else: walk_once(id,to)
    if guard_on_duty:
        guard_on_duty=false
        g.fire.stow("guard")
        if g.fire.alive("guard"):
            g.mission.targets.guard=g.L.ANCHORS.guard
            g.last_goals.erase("guard")

func check_guard():
    var m=g.mission
    if m.front_method!="help" or m.phase!="escort" or not g.fire.alive("guard") or m.velvet.guard_threatened: return
    if not m.velvet.called_guard:
        m.velvet.called_guard=true
        m.guard_leaves_at=-1.
        m.targets.erase("guard")
        g.last_goals.erase("guard")
        m.remember("Inez rang Arthur about the violet saloon. He’s coming to the quay.")
    guard_on_duty=true
    if g.fire.fighters.guard.order!="": return
    for rival in SetCrew.POSTS:
        if hostile(rival) and g.fire.alive(rival) and g.fire.can_reach("guard",rival):
            stop("guard")
            g.fire.draw("guard",false)
            g.fire.target_order("guard",rival)
            return
    walk_once("guard",Vector2(-55.8,-3.4))

func fight_orders():
    var s=g.mission.velvet
    var off=0
    for id in SetCrew.POSTS:
        if not g.fire.alive(id) or (id=="quay_lookout" and s.bought_off): off+=1
    if off>=3 or (s.deployed and not g.fire.alive("quay_captain") and off>=2):
        s.finish(g.mission,"broken")
        return
    check_guard()
    movement.advance()

func challenged_order(id,target):
    var s=g.mission.velvet
    if not s.challenged or s.phase!="posted" or target not in SetCrew.POSTS: return
    if g.location(id).distance_to(g.location(target))<=READ_DISTANCE and g.fire.targets.sees_person(g.people.nodes[target].position+Vector3.UP*1.55,g.people.nodes[id].position):
        s.fight(g.mission)
        remaining=0.

func shot(shooter,target):
    var s=g.mission.velvet
    if not s.active(): return
    if street_demo and shooter in SetCrew.POSTS and not demo_answered:
        demo_answered=true
        var enforcer=g.fire.fighters["3"]
        if g.all_selected and enforcer.armed and enforcer.order=="" and not g.people.aims.has("3") and g.fire.alive("3") and g.fire.can_reach("3",shooter):
            g.fire.target_order("3",shooter)
    if shooter.is_valid_int() and target=="guard":
        s.guard_threatened=true
        if guard_on_duty:
            guard_on_duty=false
            g.fire.stow("guard")
    if shooter.is_valid_int() and target in SetCrew.POSTS:
        s.cell_fired=true
        if not s.heard:
            var at=g.location(shooter)
            var radius_squared=pow(g.fire.R["crowd-scatter-m"],2)
            var feet=g.people.nodes[shooter].global_position
            s.heard=g.people.walkers.any(func(w): return at.distance_squared_to(w.at)<=radius_squared and g.fire.targets.sees_person(g.people.place(w.at)+Vector3.UP*1.55,feet))
        s.fight(g.mission)
    if shooter=="guard" or shooter.is_valid_int():
        for id in SetCrew.POSTS:
            if hostile(id) and g.fire.alive(id) and g.fire.can_reach(id,shooter):
                s.fight(g.mission)
                movement.opening(shooter)
                break

func advance(dt):
    var m=g.mission
    var s=m.velvet
    for id in g.fire.targets.markers:
        var visible=g.people.nodes[id].visible and g.fire.alive(id) and hostile(id)
        var ring=g.fire.targets.markers[id]
        ring.visible=visible
        if visible: ring.position=g.people.nodes[id].position+Vector3.UP*.045
    remaining-=dt
    if remaining>0.: return
    remaining=DECIDE_EVERY
    if s.deployed and sedan.visible and s.phase in ["posted","fight"]: g.people.lives.rival_visit("wheelman","Fountain Quay pickup")
    for id in SetCrew.POSTS:
        if not present(id) or not g.fire.alive(id): continue
        var at=g.location(id)
        var site="Dispatch door" if at.distance_to(SetCrew.POSTS.bay_lookout)<4. else "Fountain Court"
        if site=="Fountain Court" and at.distance_squared_to(BOARD)>18.*18.: continue
        g.people.lives.rival_visit(id,site,"interrupted" if s.phase=="fight" else "arrived")
    if not s.active():
        if s.ending!="":
            movement.states.clear()
            retreat()
        return
    if m.phase=="safe":
        if s.phase=="watching":
            s.phase="gone"
            place_car()
            return
        s.finish(m,"escaped")
        return
    relay_order()
    if not s.active(): return
    if s.bought_off and g.fire.alive("quay_lookout"):
        g.fire.stow("quay_lookout")
        walk_once("quay_lookout",Vector2(-73.,-5.))
    if s.phase=="watching":
        check_tip()
        if s.phase=="watching": quay_watch_round()
    if s.phase=="posted" and m.phase=="escort" and g.location("councillor").distance_to(g.L.ANCHORS.car)<13.:
        s.challenge(m)
        if street_demo:
            s.fight(m)
            for id in g.fire.selected(): g.fire.draw(id,true)
            m.remember("The Velvet Set have drawn. The Enforcer will answer. Click a rival to direct the cell, or press X to cease fire.")
    if s.phase=="fight": fight_orders()
