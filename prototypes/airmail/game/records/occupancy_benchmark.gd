extends RefCounted

# Timings include normal traffic, crowd, route orders, HUD, camera and renderer.
const FRAMES=900

static func run(g):
    var tree=g.get_tree()
    if DisplayServer.get_name()=="headless":
        push_error("The street benchmark needs a rendered window.")
        tree.quit(2)
        return
    g.set_process(false)
    g.set_process_unhandled_input(false)
    g.select(-1,false)
    var crossing=g.world.traffic.crossings[0]
    var start=crossing.at-crossing.axis*(crossing.half+3.5)
    for i in 4:
        var p=start+Vector2((i%2-.5)*1.24,(floori(i*.5)-.5)*1.24)
        g.people.nodes[str(i)].position=g.people.place(g.people.safe_spawn(p))
    g.camera_at(1.)
    for i in 90:
        g._process(1./60.)
        await RenderingServer.frame_post_draw
    var samples=PackedFloat64Array()
    var work=PackedFloat64Array()
    var contacts=0
    var begin=Time.get_ticks_usec()
    var previous=begin
    var ordered=g.move_to(crossing.at+crossing.axis*(crossing.half+4.))
    var command_ms=(Time.get_ticks_usec()-begin)*.001
    for i in FRAMES:
        var tick=Time.get_ticks_usec()
        g._process(1./60.)
        work.append((Time.get_ticks_usec()-tick)*.001)
        for id in ["0","1","2","3"]:
            var at=g.location(id)
            if g.nav.levels.walk.fixtures.blocked(at) or not g.world.traffic.space.pedestrian_step(at,at): contacts+=1
        await RenderingServer.frame_post_draw
        var now=Time.get_ticks_usec()
        samples.append((now-previous)*.001)
        previous=now
    samples.sort()
    work.sort()
    var across=0
    for id in ["0","1","2","3"]:
        if (g.location(id)-crossing.at).dot(crossing.axis)>crossing.half: across+=1
    var result={"revision":ProjectSettings.get_setting("application/config/version"),
        "gpu":RenderingServer.get_video_adapter_name(),"viewport":str(g.get_viewport().get_texture().get_size()),
        "frames":FRAMES,"fps":FRAMES*1000000./(previous-begin),"p95_ms":samples[ceili(FRAMES*.95)-1],
        "p99_ms":samples[ceili(FRAMES*.99)-1],"max_ms":samples[-1],"command_ms":command_ms,
        "tick_p95_ms":work[ceili(FRAMES*.95)-1],"tick_max_ms":work[-1],
        "members_across":across,"overlapping_frames":contacts,"vehicles":g.world.traffic.fleet.size()+1}
    print("HARBOUR STREET BENCHMARK ",JSON.stringify(result))
    g.silence()
    tree.unload_current_scene()
    await tree.create_timer(.16,true,false,true).timeout
    tree.quit(0 if ordered and across==4 and contacts==0 else 2)
