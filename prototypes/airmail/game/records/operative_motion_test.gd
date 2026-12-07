extends RefCounted

func playing(g,id):
    return String(g.people.animations[id].current_animation).get_file()

func check_boot_tracks(t,id,clip):
    var people=t.g.people
    var skeleton=people.motion.feet[id].get_skeleton()
    var left=skeleton.find_bone("LeftFoot")
    var right=skeleton.find_bone("RightFoot")
    # All four models face actor +Z. Tech's bind pelvis is already turned,
    # so measure perpendicular to travel in metres on the gallery.
    var across=people.nodes[id].global_basis.x.normalized()
    var player=people.animations[id]
    player.play(people.clips[id][clip],0.)
    var narrowest=INF
    for i in 32:
        player.seek(player.current_animation_length*i/32.,true)
        var feet=skeleton.get_bone_global_pose(left).origin-skeleton.get_bone_global_pose(right).origin
        # Imported armatures can carry their metre scale above the skeleton.
        narrowest=minf(narrowest,(skeleton.global_basis*feet).dot(across))
    t.expect(narrowest>.06,"%s %s keeps left and right boots on separate tracks"%[t.g.L.CREW[int(id)],clip])

func run_together(t):
    var people=t.g.people
    var finishes={}
    var phases={}
    var dt=1./60.
    for i in 4:
        var id=str(i)
        var start=Vector2(-38,-26+i)
        people.layers[id]=1
        people.nodes[id].position=people.place(start,1)
        t.expect(people.walk(id,start+Vector2(20,0),1),"Cell can run twenty metres on the Exchange gallery")
    for frame in 450:
        people.move_actors(dt,t.g)
        for i in 4:
            var id=str(i)
            var player=people.animations[id]
            if frame==0 and player.current_animation_length>0.:
                phases[roundi(1000.*player.current_animation_position/player.current_animation_length)]=true
            player.advance(dt)
            if people.paths[id].is_empty() and not finishes.has(id): finishes[id]=(frame+1)*dt
        if finishes.size()==4: break
    t.expect(phases.size()==4,"A single order starts each operative on their own foot phase")
    t.expect(finishes.size()==4,"All four finish the same length route")
    if finishes.size()==4:
        t.expect(finishes["0"]<finishes["2"] and finishes["2"]<finishes["1"] and finishes["1"]<finishes["3"],
            "Scout leads Tech and Fixer, with Enforcer last on the same order")
        t.expect(finishes["3"]-finishes["0"]>1.5,"The Scout's lead is visible over twenty metres")
        print("Exchange gallery 20 m from rest (s): ",finishes)
    t.reset()

func run(t):
    var g=t.g
    var people=g.people
    var durations={}
    for i in 4:
        var id=str(i)
        for verb in ["stride_walk","run","step_up","step_down","run_armed","fire","open_door","watch","listen","talk","hit","pass_item"]:
            t.expect(people.clips[id].has(verb),"%s can play %s"%[g.L.CREW[i],verb])
        var run_clip=people.animations[id].get_animation(people.clips[id].run)
        durations[roundi(run_clip.length*1000.)]=true
        check_boot_tracks(t,id,"stride_walk")
        if id in ["1","2"]: check_boot_tracks(t,id,"run")
    t.expect(durations.size()==4,"Four individual run cadences survive Godot import")
    t.reset()
    run_together(t)
    var id="0"
    people.nodes[id].position=people.place(Vector2(0,1.38))
    t.expect(people.walk(id,Vector2(0,-.80)),"Scout can take the Records stairs")
    var ascent=false
    for i in 70:
        people.move_actors(.04,g)
        ascent=ascent or playing(g,id)=="step_up"
    t.expect(ascent,"Ascending feet use the step-up action on the real Records flight")
    t.expect(people.walk(id,Vector2(0,1.50)),"Scout can descend the Records stairs")
    var descent=false
    for i in 70:
        people.move_actors(.04,g)
        descent=descent or playing(g,id)=="step_down"
    t.expect(descent,"Descending selects the different lowering action")
    t.reset()
    people.nodes["1"].position=people.place(Vector2(-11.4,-29.50))
    g.approach("dispatch_door")
    var reach_at=null
    var opened=false
    for i in 180:
        g.advance(.035)
        if playing(g,"1")=="open_door" and reach_at==null: reach_at=g.location("1")
        opened=opened or g.nav.rooms.entry.travel>.98
    t.expect(reach_at!=null and reach_at.distance_to(g.L.Rooms.DISPATCH_DOOR)<1.,
        "The hand reaches at the Dispatch touch plate")
    t.expect(opened and g.nav.rooms.at_room(g.location("1"))=="dispatch_door","The pocket door clears before the Fixer enters")
    t.reset()
    people.motion.order("3",Vector2.ZERO,PackedVector2Array([Vector2(0,12)]))
    t.expect(people.motion.runners["3"],"A distant order runs")
    people.motion.order("3",Vector2.ZERO,PackedVector2Array([Vector2(0,1)]))
    t.expect(not people.motion.runners["3"],"A short order walks")
    g.fire.draw("3",true)
    people.motion.advance(people,"3","run",.38,.1,g)
    t.expect(playing(g,"3")=="draw","Movement cannot interrupt drawing")
    g.fire.clock=g.fire.fighters["3"].draw_end+.01
    people.motion.advance(people,"3","run",.38,.1,g)
    t.expect(playing(g,"3")=="run_armed","Armed running keeps the carbine's fitted grips")
    people.animate("3","fire",1.,true)
    people.animations["3"].advance(.19)
    people.animate("3","fire",1.,true)
    t.expect(people.animations["3"].current_animation_position<.01,"A second discharge restarts the recoil")
    t.reset()
