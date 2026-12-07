extends RefCounted

func step(g,seconds):
    for i in ceili(seconds*20.): g.fire.advance(.05)

func check_fixer_holster(t):
    var g=t.g
    var id="1"
    var player=g.people.animations[id]
    var rig=g.fire.effects.rigs[id]
    var hip=rig.skeleton.find_bone("Hips")
    var at=func(bone): return g.people.nodes[id].to_local(rig.skeleton.to_global(rig.skeleton.get_bone_global_pose(bone).origin))
    var gear_visible=func(value): return rig.gear.all(func(part): return part.visible==value)
    var dt=1./60.
    var tick=func():
        player.advance(dt)
        g.fire.advance(dt)
        g.people.motion.tick(g.people,dt,g)
    # Use the equipped pose that actually precedes the order in the street.
    for i in 76: tick.call()
    var start_height=at.call(hip).y
    var lowest=start_height
    g.fire.stow(id)
    for i in 29:
        tick.call()
        lowest=minf(lowest,at.call(hip).y)
    var belt=at.call(rig.hand)-at.call(hip)
    t.expect(lowest>start_height-.06 and absf(belt.y)<.09 and belt.z<-.12,
        "Fixer stays upright and brings her glove to the back of her belt")
    t.expect(gear_visible.call(true),"All three pistol pieces stay with the glove until belt contact")
    for i in 3: tick.call()
    t.expect(gear_visible.call(false) and player.current_animation==g.people.clips[id].holster,
        "The pistol leaves the hand at contact and the empty hand continues")
    for i in 30: tick.call()
    t.expect(gear_visible.call(false) and player.current_animation==g.people.clips[id].idle,
        "Fixer finishes the gesture in her standing idle")

func button(g,kind,pos,elapsed,travel=Vector2.ZERO):
    var e=InputEventMouseButton.new()
    e.button_index=kind
    e.position=pos
    g.orbit.press(e,g)
    g.orbit.pressed_at-=roundi(elapsed*1000.)
    if travel!=Vector2.ZERO:
        var motion=InputEventMouseMotion.new()
        motion.position=pos+travel
        motion.relative=travel
        g.orbit.motion(g,motion)
        e.position=motion.position
    g.orbit.release(g,e)

func run(t):
    var g=t.g
    var f=g.fire
    var saved=g.snapshot()
    var before=g.camera.transform
    var victim="quay_lookout"
    for id in ["0","1","2","3"]:
        t.expect(f.effects.rigs[id].gear.size()>0 and f.effects.rigs[id].gear.all(func(n): return not n.visible),"Stowed original weapon on "+id)
        t.expect(g.people.clips[id].has_all(["draw","aim","fire","holster","walk_armed","down"]),"Playable weapon takes for "+id)
    t.expect(g.people.nodes["1"].find_child("FixerPonytail",true,false)!=null and f.effects.rigs["1"].gear.size()==3,"Fitted v158 Fixer in the playable cell")
    t.expect(not f.issue("") and not f.issue("councillor") and not f.issue("0"),"Open pavement, passengers and squad are protected")
    t.expect(not f.targets.clear_line(Vector3(-78,2,-24),Vector3(-78,8,-24)) or
        not f.targets.clear_line(Vector3(-18,3,-32),Vector3(-18,15,-32)),"Building geometry stops a shot")
    var empty=f.targets.miss_contact(g,Vector3(-50,130,-6),Vector3(-50,133,-6),3.)
    t.expect(empty.normal==Vector3.ZERO,"An unobstructed miss has no contact effect")
    var street=f.targets.miss_contact(g,Vector3(-52,1.8,-7),Vector3(-52,-1,-7),4.)
    t.expect(street.normal==Vector3.UP and absf(street.point.y)<.30,"Stone chips originate at surveyed pavement")
    var aim=f.targets.subject(g,victim)
    g.camera.look_at_from_position(aim+Vector3(0,3.,5.),aim)
    var pos=g.camera.unproject_position(aim)
    t.expect(f.targets.at_pointer(g,pos)!=victim,"Meridian Tickets blocks the lookout behind its wall")
    g.camera.look_at_from_position(aim+Vector3(0,3.,-4.),aim)
    pos=g.camera.unproject_position(aim)
    t.expect(f.targets.at_pointer(g,pos)==victim,"Physical lookout can be ordered from the camera")
    g.select(1,false)
    var start_shots=f.shots
    button(g,MOUSE_BUTTON_RIGHT,pos,.12)
    t.expect(f.fighters["1"].order=="","Quick secondary click in a quiet street")
    button(g,MOUSE_BUTTON_RIGHT,pos,.8,Vector2(24,0))
    t.expect(f.fighters["1"].order=="" and f.shots==start_shots,"Dragging a held target orbits without firing")
    button(g,MOUSE_BUTTON_RIGHT,pos,.5)
    t.expect(f.fighters["1"].order==victim and f.effects.rigs["1"].gear[0].visible,"Hold then release commits the Fixer")
    step(g,1.8)
    t.expect(f.shots==start_shots,"Draw and acquire precede the first shot")
    step(g,.40)
    t.expect(f.discharges.get("1",0)>0 and f.fighters[victim].order=="1","Unity shot and rival response")
    t.expect(f.trail==f.R["gunfire-trail"] and f.alert==f.R["gunfire-alert"],"Gunfire makes one city incident")
    f.action()
    var count=f.discharges.get("1",0)
    step(g,2.2)
    t.expect(f.discharges.get("1",0)==count and f.discharges.get(victim,0)>0,"Cease stops our agent and leaves the rival's order live")
    g.select(-1,false)
    t.expect(f.issue(victim) and f.fighters["0"].order=="" and f.fighters["3"].order=="","Mixed selection orders only drawn agents")
    var state=g.snapshot()
    t.expect(g.apply_snapshot(state) and f.trail==f.R["gunfire-trail"] and f.fighters["1"].armed and f.fighters["1"].order=="","Reload retains consequences and restores manual control")
    check_fixer_holster(t)
    var station="square_panel"
    var lamp=g.world.streets.lamps[station].global_position
    t.expect(f.targets.subject(g,"eye_"+station).y>lamp.y+4.,"The square mast is struck at its raised optical head")
    g.select(3,false)
    g.people.nodes["3"].position=lamp+Vector3(2,-1.4,2)
    t.expect(f.issue("eye_"+station),"Camera is a physical alternative target")
    step(g,2.05)
    var cards=f.effects.bursts.batch
    t.expect(cards.count>0 and cards.multimesh.visible_instance_count>0,"Camera strike enters the shared effects batch")
    var has_glass=false
    for i in cards.count:
        if cards.particles[i].tile==cards.Tile.GLASS:has_glass=true
    t.expect(has_glass,"The camera releases lens fragments")
    step(g,.15)
    t.expect(g.mission.held.get(station,false),"Camera fire interrupts the circuit")
    var casualty=g.snapshot()
    casualty.combat.health["1"]=0
    casualty.combat.health["quay_lookout"]=0
    t.expect(g.apply_snapshot(casualty) and not f.alive("quay_lookout") and not f.targets.markers.quay_lookout.visible,"A downed lookout stays out after reload")
    t.expect(not f.alive("1") and "1" not in f.selected(),"An incapacitated agent cannot receive another order")
    var old=saved.duplicate(true)
    old.erase("combat")
    t.expect(g.apply_snapshot(old) and f.alive("1") and f.trail==0 and not f.fighters["1"].armed,"Earlier Handover saves open with a peaceful street")
    g.apply_snapshot(saved)
    t.expect(cards.count==0 and not cards.visible and not f.effects.bursts.light.visible,"Loading a shift clears transient effects and their light")
    g.camera.transform=before
    print("OFFICE CELL FIRING ",t.errors)
