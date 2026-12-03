extends RefCounted

const Services=preload("res://records/street_services.gd")

func printed_corners(mesh):
    var data=mesh.surface_get_arrays(0)
    var points={}
    for i in data[Mesh.ARRAY_VERTEX].size():
        var stock=floori(data[Mesh.ARRAY_TEX_UV2][i].x*16.)
        if stock<8 or stock>13:continue
        if not points.has(stock):points[stock]=[]
        points[stock].append(data[Mesh.ARRAY_VERTEX][i])
    return points

func same_print(a,b):
    if a.is_empty() or a.size()!=b.size():return false
    for slot in a:
        if not b.has(slot):return false
        for point in a[slot]:
            if not b[slot].any(func(v):
                var delta=(v-point).abs()
                # Bottle labels wrap around the coarser cylinder at squad zoom.
                return maxf(delta.x,delta.y)<.003 and delta.z<(.019 if slot==8 else .003)):return false
    return true

func receiving_lane(t):
    var g=t.g
    var works=g.world.harbour.get_node("Tramworks receiving")
    var batches=works.find_children("*","MeshInstance3D",true,false)
    t.expect(batches.size()==1 and batches[0].mesh.get_surface_count()==1 and
        batches[0].mesh.surface_get_array_index_len(0)<6500*3,"Receiving frontage and litter share one bounded mesh")
    var layout=Services.WORKS.data
    var front=Vector2(layout.front[0],layout.front[1])
    var legacy=g.snapshot()
    legacy.layout=9
    for item in [layout.cart,layout.empties,layout.bin]:
        var at=front-Vector2(item[0],item[1])
        t.expect(not g.nav.clear(at),"Freight footprints keep the cell and porters out of the load")
        legacy.actors["2"]=[at.x,at.y]
        legacy.aims["1"]=[at.x,at.y]
        t.expect(g.apply_snapshot(legacy) and g.nav.clear(g.location("2")) and
            g.nav.clear(g.people.aims.get("1",g.location("1"))),"Restore a previous save beside the freight")
    t.reset()
    for i in 38:
        t.expect(g.nav.clear(Vector2(-56.+i*.5,23.)), "Continuous porter and pedestrian lane at the works")
    t.expect(not g.nav.route(g.location("0"),Vector2(-49.,23.)).is_empty(),"Cell can walk from the civic block to Tramworks Lane")

func run(t):
    var g=t.g
    receiving_lane(t)
    var displays=g.world.harbour.get_node("Street machines")
    var contacts=g.world.streets.machines.contacts
    var audited={"market_drinks":1.20,"lyric_drinks":.72,"radio_daily":.034,"lido_drinks":.035,"zephyr_press":.032}
    t.expect(contacts.stamps.size()==Services.SITES.size()+g.runner.bots.size(),"One contact footprint for every working machine")
    for id in ["exchange_press","exchange_drinks","clock_daily"]:
        var near_print=printed_corners(displays.get_node(id+"_Near").mesh)
        var play_print=printed_corners(displays.get_node(id+"_Play").mesh)
        t.expect(same_print(near_print,play_print) and same_print(play_print,near_print),
            "Every printed cover, bottle label and masthead stays on the same shelf at "+id)
    for id in Services.SITES:
        var site=Services.SITES[id]
        var counter=Services.counter(id)
        t.expect(not g.nav.clear(site[1]) and g.nav.clear(counter),"Pavement and counter at "+id)
        var near=displays.get_node(id+"_Near")
        var play=displays.get_node(id+"_Play")
        t.expect(near.mesh.get_surface_count()==1 and play.mesh.get_surface_count()==1 and
            near.material_override==play.material_override and near.custom_aabb==play.custom_aabb and
            near.visibility_range_end==play.visibility_range_begin,"Street machine tiers at "+id)
        var actual=audited.get(id,0.)
        for body in [near,play]:
            t.expect(absf(body.position.y+body.mesh.get_aabb().position.y-actual)<.002,
                "Plinth touches the surveyed pavement at "+id)
        var eye=g.people.place(counter)+Vector3.UP
        var ray=(near.position+Vector3.UP-eye).normalized()
        t.expect(g.world.streets.machines.hit(eye,ray,6.)==id,"Select "+id+" from the counter")
        var region=g.nav.levels.walk.region_at(counter)
        var reachable=false
        for run_data in g.runner.bots:
            if g.nav.levels.walk.region_at(run_data.at).id==region.id and not g.nav.route(run_data.at,counter).is_empty():
                reachable=true
                break
        t.expect(reachable,"Public approach to "+id)

    var legacy=g.snapshot()
    legacy.layout=8
    var former=Services.SITES.exchange_press[1]
    legacy.actors["1"]=[former.x,former.y]
    t.expect(g.apply_snapshot(legacy) and g.nav.clear(g.location("1")),"Restore an older save on the kiosk footprint")
    t.reset()
    t.talk("exchange_drinks","soda")
    t.expect(g.mission.balance==2,"One dollar spent at the Sunpop coin slide")
    g.mission.balance=0
    t.expect(not g.mission.act("exchange_drinks","soda",1),"Coin slide refuses an empty pocket")
    g.approach("exchange_press")
    t.until(func():return g.speaker=="exchange_press","Walk to the news kiosk")
    var bulletin=g.mission.words("exchange_press")
    g.mission.shift_passed=true
    t.expect(g.mission.words("exchange_press")!=bulletin,"The news kiosk carries the late edition")
    t.reset()

    preload("res://records/robot_motion_test.gd").new().run(t)
    var robots=g.runner.bots
    var visits=[]
    var clearances=[]
    var left_pavement={}
    for bot in robots:
        visits.append({})
        clearances.append(INF)
        if bot!=g.runner.patrol:
            var paint=g.runner.kit.paint
            t.expect(paint.get_shader_parameter("paint_sheet") and paint.get_shader_parameter("service_response") and
                range(bot.lods[1].mesh.get_surface_count()).any(func(i):return bot.lods[1].get_active_material(i)==paint),
                "Shared service paint on both robot tiers")
            var foot=bot.lods[1].position.y+bot.lods[1].mesh.get_aabb().position.y
            t.expect(absf(foot-bot.bottom)<.002,"Both robot tiers meet the same surface")
            t.expect(bot.lods.size()==2 and bot.lods[1].mesh.get_surface_count()<=2,"Batched robot tier for "+str(bot.body.name))
    var districts=[Vector2(-58,-22),Vector2(-60,-225),Vector2(33,105),Vector2(-240,193),Vector2(-287,-181)]
    for tick in 1500:
        g.camera.position=g.people.place(districts[floori(tick/300.)])+Vector3.UP*4
        g.advance(.1)
        g.people.update_crowd(.1,g.mission.clock)
        for i in robots.size():
            var bot=robots[i]
            if not g.nav.clear(bot.at):left_pavement[bot.body.name]=bot.at
            for j in bot.stops.size():
                if bot.at.distance_squared_to(bot.stops[j])<.12:visits[i][j]=true
            for site in Services.SITES.values():
                if bot.at.distance_squared_to(site[1])>16.:continue
                var box=Services.area(site)
                var edge=bot.at.distance_to(bot.at.clamp(box.position,box.end))-bot.radius
                clearances[i]=minf(clearances[i],edge)
    t.expect(left_pavement.is_empty(),"Machines stay on walkable pavement through turns: "+str(left_pavement))
    for i in robots.size():
        if robots[i]==g.runner.patrol:continue
        t.expect(visits[i].size()==robots[i].stops.size(),"Complete the working round for "+str(robots[i].body.name))
        t.expect(clearances[i]>=0.,"Full robot body clears street furniture for "+str(robots[i].body.name))
    print("HARBOUR STREET SERVICES ",Services.SITES.size()," counters and ",robots.size()-1," utility rounds ",t.errors)
