extends RefCounted

func check_motor_surfaces(t,traffic):
    for vehicle in traffic.TYPES+["Tram"]:
        var near=traffic.assets[vehicle+"Near"]
        var far=traffic.assets[vehicle+"Far"]
        t.expect(near.get_surface_count()==2 and far.get_surface_count()==2 and
            far.surface_get_material(1)==near.surface_get_material(1),"Glazing survives the range change on "+vehicle)
    for vehicle in traffic.TYPES:
        for tier in ["Near","Far"]:
            var mesh=traffic.assets[vehicle+tier]
            var surface=mesh.surface_get_arrays(0)
            var stock=surface[Mesh.ARRAY_TEX_UV2]
            var mapped=false
            if stock!=null and stock.size()==surface[Mesh.ARRAY_VERTEX].size():
                var extent=Rect2(stock[0],Vector2.ZERO)
                for uv in stock:extent=extent.expand(uv)
                mapped=extent.size.x>.8 and extent.size.y>.8
            t.expect(mapped,vehicle+tier+" keeps two-dimensional coachwork coordinates")

func check_crossings(t,traffic):
    var signals = traffic.Signals
    t.expect(traffic.crossings.size()==6,"Six playable street crossings have signals")
    var aspects = [signals.cycle(2.,0),signals.cycle(8.,0),signals.cycle(12.,0),signals.cycle(15.,0)]
    t.expect(aspects[0].x==signals.WALK and aspects[1].x==signals.CLEARING and
        aspects[2].x==signals.STOP and aspects[3].x==signals.ARRIVING,"Four distinct pedestrian indications")
    t.expect(aspects[1].y==3 and aspects[1].z>signals.cycle(9.,0).z and
        aspects[3].z<signals.cycle(16.,0).z,"Clearance drains and arrival refills the pavement clock")
    var library = signals.KIT.instantiate()
    for c in traffic.crossings:
        var base = "Crossing%d" % c.slot
        var near_mesh = library.get_node(base+"/Body").mesh
        var far_mesh = library.get_node(base+"_L1/Body").mesh
        var uv2 = far_mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
        var corners = 0
        for uv in uv2:
            if is_equal_approx(uv.x,12.): corners+=1
        t.expect(corners == roundi(c.half*8)*4,"Both LED rows retain their exact centre count in the distance")
        t.expect(far_mesh.surface_get_array_index_len(0)<near_mesh.surface_get_array_index_len(0)*.45,
            "Far hardware reduces the triangle count while retaining the signal faces")
    library.free()
    var receivers = {}
    for car in traffic.fleet:
        for gate in car.gates: receivers[gate[1].slot]=true
    t.expect(receivers.size()==traffic.crossings.size(),"Each walking strip has a yielding motor lane")
    for c in traffic.crossings:
        var across=Vector2(-c.axis.y,c.axis.x)
        var blocked=[]
        for side in [-1,1]:
            for step in 9:
                for lane in range(-floori(c.width*2.),floori(c.width*2.)+1):
                    var p=c.at+c.axis*side*(c.half+step*.5)+across*lane*.5
                    if not t.g.nav.clear(p): blocked.append(p)
        t.expect(blocked.is_empty(),"Clear receiving pavement on "+str(c.at)+" at "+str(blocked))
        for lane in [-1.,0.,1.]:
            var centre=c.at+across*lane*(c.width-.45)
            var end=c.axis*(c.half+4.)
            var path=t.g.nav.route(centre-end,centre+end)
            var direct=t.g.nav.clear(centre-end) and t.g.nav.clear(centre+end) and not path.is_empty()
            for point in path:
                if absf((point-centre).dot(across))>.52: direct=false
            t.expect(direct,"Walk through both kerbs and four metres beyond the studs at "+str(centre))
        t.expect(c.materials.size()==2,"Paired heads and flush road lights share their crossing state")
        var a = c.at-c.axis*(c.half+.6)
        var b = c.at-c.axis*(c.half+.1)
        var saved = c.aspect
        signals.set_aspect(c,aspects[0])
        t.expect(traffic.signal_allows(a,b),"Green admits a walker on "+str(c.at))
        signals.set_aspect(c,aspects[1])
        t.expect(not traffic.signal_allows(a,b) and traffic.signal_allows(b,c.at),"Amber holds new arrivals and lets walkers finish")
        t.expect(traffic.occupied(c,[c.at]) and not traffic.occupied(c,[a]),"The approach is clear of the live carriageway")
        signals.set_aspect(c,saved)
    var rocket = traffic.crossings.filter(func(c):return traffic.crosses_track(c))[0]
    var x = traffic.tram.position.x
    traffic.tram.position.x = rocket.at.x
    traffic.update_signals(2.-rocket.phase*7.2,[])
    t.expect(rocket.aspect.x==signals.STOP,"A tram across the walking strip holds both pedestrian signals red")
    traffic.tram.position.x = x
    traffic.update_signals(t.g.mission.clock,[])

func check_old_market_save(t):
    var g=t.g
    var levels=g.nav.levels
    var i=levels.lifts.find_custom(func(l):return l.name=="Rocket Market")
    var current=g.snapshot()
    var old=current.duplicate(true)
    old.layout=7
    old.actors["0"]=[-65,18.35]
    old.actors["1"]=[-65,21]
    old.actors["2"]=[-34.5,4.5] # Previously open pavement at the new Orbit Walk footing.
    old.transit.cars[i]={"target":2,"y":11.5,"dwell":0.}
    for id in ["0","1"]:
        old.transit.rides[id]={"stage":"riding" if id=="0" else "waiting","lift":i,
            "source":0,"target":2,"goal":[-65,21]}
    t.expect(g.apply_snapshot(old),"Restore a save from before the market lift moved")
    t.expect(g.location("0").is_equal_approx(levels.lifts[i].at+levels.seating("0")) and
        absf(g.people.nodes["0"].position.y-11.545)<.01,"Rider stays in the moving cabin at its saved height")
    t.expect(g.location("1").is_equal_approx(levels.sill(i,0)) and
        g.people.aims["1"].is_equal_approx(levels.sill(i,2)),"Waiting rider and destination follow the new doors")
    t.expect(g.nav.clear(g.location("2")),"Restore the cell onto clear pavement beside the new pier")
    var old_crossing = current.duplicate(true)
    old_crossing.layout = 10
    old_crossing.actors["3"] = [-26.5,1.25]
    t.expect(g.apply_snapshot(old_crossing) and g.nav.clear(g.location("3")) and
        g.location("3").distance_to(Vector2(-26.5,1.25))>.5,"A save on the former Quay crossing resumes on pavement")
    old_crossing.layout=11
    old_crossing.actors["3"]=[-26.5,-14]
    old_crossing.aims["3"]=[-26.5,-15]
    t.expect(g.apply_snapshot(old_crossing) and g.nav.clear(g.location("3")) and
        g.people.aims.has("3") and g.nav.clear(g.people.aims["3"]),"Restore a walker and order from the old Annex strip")
    t.expect(g.apply_snapshot(current),"Restore current traffic test setup")

func check_records_approach(t):
    var g=t.g
    var current=g.snapshot()
    var crossing=g.world.traffic.crossings[0]
    var start=crossing.at-crossing.axis*(crossing.half+3.5)
    g.select(0,false)
    g.people.nodes["0"].position=g.people.place(start)
    t.expect(g.move_to(g.L.ANCHORS.public),"Order the Scout from Orbit Walk to the public entrance")
    t.until(func(): return g.location("0").distance_to(g.L.ANCHORS.public)<.12,"Reach the Civic Records steps from Orbit Walk")
    t.expect(g.apply_snapshot(current),"Restore the squad after the street walk")

func run(t):
    var g=t.g
    check_old_market_save(t)
    check_records_approach(t)
    check_motor_surfaces(t,g.world.traffic)
    check_crossings(t,g.world.traffic)
    var levels=g.nav.levels
    g.select(-1,false)
    t.expect(g.move_to(Vector2(-56.,-23.1),1,0),"Board the Exchange lift as a cell")
    t.until(func(): return g.people.trips.has("1") and g.people.trips["1"].stage=="riding" and g.people.nodes["1"].position.y>3.,"A real moving gallery lift")
    var held_y=g.people.nodes["1"].position.y
    var saved=JSON.parse_string(JSON.stringify(g.snapshot()))
    t.expect(g.apply_snapshot(saved) and absf(g.people.nodes["1"].position.y-held_y)<.04,"Resume aboard the lift")
    t.until(func(): return g.people.aims.is_empty(),"Cell arrives at Exchange Gallery")
    for i in 4:
        t.expect(g.people.layers[str(i)]==1 and absf(g.people.nodes[str(i)].position.y-9.455)<.06,"Squad on the physical gallery "+str(i))
    t.expect(g.move_to(Vector2(-36.,-4.),2,1),"Transfer at Clock Hall and follow the Quay House skywalk")
    t.until(func(): return g.people.aims.is_empty(),"Sky concourse reachable")
    for i in 4:t.expect(g.people.layers[str(i)]==2,"Cell reached the concourse "+str(i))
    g.camera_at(2.)
    t.expect(g.camera_height>22.,"Follow the squad to the sky concourse")
    var scene_hit=g.world.infrastructure.hit(Vector3(-36.,52,-4.),Vector3.DOWN)
    t.expect(scene_hit!=null and scene_hit[1]==2,"Pick the high walking surface")
    g.select(1,false)
    var east=levels.lifts.find_custom(func(l):return l.name=="East landing")
    t.expect(g.move_to(levels.sill(east,0),0,east),"Cross the skywalk to the East landing lift")
    t.until(func(): return g.people.trips.has("1") and g.people.trips["1"].stage=="riding" and g.people.nodes["1"].position.y<20.,"East landing lift in descent")
    t.expect(g.move_to(g.L.ANCHORS.well),"Change destination during a lift ride")
    t.until(func(): return not g.people.aims.has("1"),"Leave the lift toward the fountain")
    t.expect(g.people.on_ground("1") and g.location("1").distance_to(g.L.ANCHORS.well)<.1,"Street after a cross-precinct upper loop")
    var under=Vector2(-55.,-24.)
    t.expect(g.move_to(under),"Street route underneath Exchange Gallery")
    t.until(func(): return not g.people.aims.has("1"),"Reaching street below viaduct")
    t.expect(absf(g.people.nodes["1"].position.y)<.1,"Ground remains independent of deck")
    t.expect(g.world.traffic.departures>1 and g.world.traffic.stopped>0,"Live shuttle and yielding motor traffic")
    for car in g.world.traffic.fleet:
        t.expect(car.body.position.y<0. and car.body.mesh!=null,"Traffic sits on the recessed road")
    # Put all members back onto the street before the independent mission runs.
    g.select(-1,false)
    g.move_to(g.L.START[1])
    t.until(func(): return g.people.aims.is_empty(),"Return all operatives to the street")
    print("OFFICE GALLERY AND TRAFFIC CHECKS ",t.errors)
