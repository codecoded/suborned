extends "res://review.gd"

const Fixture = preload("res://fixtures.gd")
const Motion = preload("res://records/operative_motion.gd")
const LIBRARY = preload("res://moves.json")
var selected=1
var move_id="stride_walk"
var compare=false
var matched=false
var props=true
var repeating=true
var playing=false
var elapsed=0.
var rate=1.
var heading=38.
var elevation=11.
var zoom=1.
var duration=1.
var report_in=0.
var kits=[]
var host
var bridge

func _ready():
    caption.free()
    if "--blue-docket" in OS.get_cmdline_user_args():
        get_tree().change_scene_to_file.call_deferred("res://docket/stage.tscn")
        return
    for i in ROLES.size():
        panel(i)
        var v=views[i]
        v.label.hide()
        var kit=Fixture.new()
        kit.setup(v,i)
        kits.append(kit)
        # The light, inspection flight, door and surfaces are the existing cell
        # proof stage. The production animation players stay in manual sampling mode.
        v.panel.get_child(0).render_target_update_mode=SubViewport.UPDATE_WHEN_PARENT_VISIBLE
    resized.connect(layout)
    layout()
    configure_duration()
    draw_pose()
    if "--showcase-test" in OS.get_cmdline_user_args():
        call_deferred("test_library")
    elif OS.has_feature("web"):
        host=JavaScriptBridge.get_interface("window")
        bridge=JavaScriptBridge.create_callback(receive_command)
        host.showcaseCommand=bridge
        host.stageOnline()

func layout():
    var box_size=get_viewport_rect().size
    if views.size()!=4 or box_size.x<=0 or box_size.y<=0: return
    for i in views.size():
        var container=views[i].panel
        container.visible=compare or selected==i
        if compare:
            var extent=(box_size*.5).floor()
            container.position=Vector2(i%2,floori(i/2.))*extent
            container.size=Vector2(extent.x if i%2==0 else box_size.x-extent.x,
                extent.y if i<2 else box_size.y-extent.y)-Vector2.ONE
        else:
            container.position=Vector2.ZERO
            container.size=box_size

func verb_for(i):
    return SPECIAL[i] if move_id=="special" else move_id

func clip_length(i):
    return views[i].player.get_animation(verb_for(i)).length

func configure_duration():
    duration=clip_length(selected)
    if compare and not matched:
        for i in views.size(): duration=maxf(duration,clip_length(i))

func local_time(i, clock, length):
    if matched and compare:
        return clock/duration*length
    var moving_shot=move_id in ["walk_fire","run_fire"]
    if compare and repeating and i!=selected and (moving_shot or move_id.trim_suffix("_armed") in Motion.STRIDES):
        var delta_phase=float(GAITS.data.operatives[i].entry_phase)-float(GAITS.data.operatives[selected].entry_phase)
        return clock+delta_phase*length*(.5 if moving_shot else 1.)
    return clock

func draw_pose():
    for i in views.size():
        if not compare and selected!=i: continue
        var v=views[i]
        var verb=verb_for(i)
        var player:AnimationPlayer=v.player
        var length=clip_length(i)
        var cycle=verb in Motion.LOOPS or verb in ["drive","seated","in_cover","low_hold","walk_fire","run_fire"]
        var at_end=not playing and is_equal_approx(elapsed,duration)
        var clock=elapsed if cycle else fposmod(elapsed,duration)
        if at_end or not repeating: clock=minf(elapsed,duration)
        var local=local_time(i,clock,length)
        var t=clampf(local,0.,length)
        if cycle and repeating and not at_end: t=fposmod(local,length)
        if player.assigned_animation!=verb or not player.is_playing(): player.play(verb,0.)
        player.seek(t,true)
        player.advance(0.)
        var gait=GAITS.data.operatives[i]
        var base=verb.trim_suffix("_armed")
        var speed=0.
        if base in ["step_up","step_down"]: speed=2.*GAITS.data.stairs.tread/length
        if base in ["walk","stride_walk"]: speed=gait.get("walk_speed",GAITS.data.walk_speed)
        if verb=="walk_fire": speed=gait.get("walk_speed",GAITS.data.walk_speed)
        if base=="run" or verb=="run_fire": speed=gait.run_speed
        if verb=="drive": speed=TAU*8.*.315/length
        kits[i].pose(verb,t,local*speed,t/length,props,speed)
        var yaw=deg_to_rad(heading)+v.rig.rotation.y
        var pitch=deg_to_rad(elevation)
        var at=Vector3(0,.94,0)
        var height=2.36
        if verb in Fixture.Props.CARS or verb in Fixture.Props.COVER:
            var skeleton=kits[i].rig
            var hips=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
            if verb in Fixture.Props.CARS:
                at=Vector3(lerpf(.38,hips.x,.62),.83,0)
                height=2.64
            else:
                at=Vector3(hips.x*.74,.87,hips.z*.55)
        v.camera.size=height/zoom
        if v.panel.size.x/maxf(v.panel.size.y,1.)<.85: v.camera.size/=maxf(.66,v.panel.size.x/v.panel.size.y/.85)
        v.camera.position=at+5.*Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
        v.camera.look_at(at)

func report(ended=false):
    if host:
        var at=minf(elapsed,duration) if not repeating or not playing and is_equal_approx(elapsed,duration) else fposmod(elapsed,duration)
        host.stageTick(at,duration,playing,ended,elapsed,move_id,selected)

func receive_command(args):
    if args.size()!=1: return
    var cmd=JSON.parse_string(str(args[0]))
    if not cmd is Dictionary: return
    apply_command(cmd)

func apply_command(cmd):
    var role=clampi(int(cmd.get("role",selected)),0,3)
    var wanted=str(cmd.get("move",move_id))
    var actual=SPECIAL[role] if wanted=="special" else wanted
    if not views[role].player.has_animation(actual): return
    var changed=selected!=role or wanted!=move_id
    var old_compare=compare
    var previous_time=fposmod(elapsed,duration) if playing and repeating else minf(elapsed,duration)
    selected=role
    move_id=wanted
    compare=cmd.get("compare",compare)
    matched=cmd.get("matched",matched)
    props=cmd.get("props",props)
    var was_looping=repeating
    repeating=cmd.get("loop",repeating)
    if was_looping and not repeating: elapsed=previous_time
    rate=clampf(float(cmd.get("rate",rate)),.1,3.)
    heading=float(cmd.get("yaw",heading))
    elevation=clampf(float(cmd.get("pitch",elevation)),-4.,65.)
    zoom=clampf(float(cmd.get("zoom",zoom)),.7,1.75)
    if changed or old_compare!=compare: layout()
    configure_duration()
    if changed: elapsed=0.
    if cmd.has("time"): elapsed=clampf(float(cmd.time),0.,duration)
    if cmd.has("absolute") and compare and repeating: elapsed=maxf(0.,float(cmd.absolute))
    if cmd.has("play"):
        if cmd.play and not playing and is_equal_approx(elapsed,duration) and not cmd.has("time"): elapsed=0.
        playing=cmd.play
    draw_pose()
    report()

func _process(dt):
    if not playing: return
    elapsed+=dt*rate
    var ended=not repeating and elapsed>=duration
    if ended:
        elapsed=duration
        playing=false
    draw_pose()
    report_in-=dt
    if report_in<=0. or ended:
        report(ended)
        report_in=.075

func test_library():
    var failures=[]
    var count=0
    for i in ROLES.size():
        var expected=[]
        for category in LIBRARY.data.groups:
            for entry in category[1]:
                var verb=SPECIAL[i] if entry[0]=="special" else str(entry[0])
                expected.append(verb)
                if not views[i].player.has_animation(verb):
                    failures.append(ROLES[i]+"/"+verb)
                    continue
                apply_command({"role":i,"move":entry[0],"compare":false,"play":false})
                apply_command({"time":duration*.42})
                if views[i].player.assigned_animation!=verb or not is_equal_approx(views[i].player.current_animation_position,duration*.42):
                    failures.append("Seek "+ROLES[i]+"/"+verb)
                count+=1
        for key in views[i].player.get_animation_list():
            if key!="RESET" and not key in expected: failures.append("Unlisted "+str(key))
    var release=Fixture.GEAR.data["holster-ticks"]*.1
    for at in [release-.04, release+.04, release-.04]:
        apply_command({"role":1,"move":"holster","compare":false,"time":at,"play":false})
        if not views[1].gear.all(func(piece): return piece.visible==(at<release)):
            failures.append("Fixer holster contact when scrubbing at "+str(at))
    for i in ROLES.size():
        var scene_props=kits[i].actions
        for sample in [[.52,true],[.03,false],[.52,true]]:
            apply_command({"role":i,"move":"enter_car","time":clip_time(i,"enter_car",sample[0]),"props":true,"play":false})
            if not scene_props.car.visible or (absf(scene_props.door.rotation.y)>1.)!=sample[1]:
                failures.append(ROLES[i]+" door pose")
        apply_command({"move":"drive","time":clip_time(i,"drive",.25)})
        if absf(scene_props.wheel.rotation_degrees.z-Fixture.Props.CONTACTS.data.steer_degrees)>.01:
            failures.append(ROLES[i]+" wheel")
        apply_command({"move":"seated","props":false})
        if scene_props.car.visible or scene_props.chair.visible: failures.append(ROLES[i]+" hidden fixture")
        for sample in [[.14,true],[.12,false],[.14,true]]:
            apply_command({"move":"run_fire","time":clip_time(i,"run_fire",sample[0]),"props":true})
            if (scene_props.shot_age>=0.)!=sample[1] or not views[i].gear.all(func(piece): return piece.visible):
                failures.append(ROLES[i]+" moving discharge")
    apply_command({"compare":true,"move":"special","time":.4})
    for i in ROLES.size():
        if not views[i].panel.visible or views[i].player.assigned_animation!=SPECIAL[i]: failures.append("Compare "+ROLES[i])
    if failures.is_empty():
        print("SHOWCASE TEST PASS · ",count," imported character clips, scrubbing and four role actions")
    else: printerr(failures)
    get_tree().quit(0 if failures.is_empty() else 1)

func clip_time(role: int, verb: String, phase: float) -> float:
    return views[role].player.get_animation(verb).length*phase
