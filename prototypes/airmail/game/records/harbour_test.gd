extends RefCounted

func run(t):
    var g=t.g
    preload("res://records/office_cafe_test.gd").new().run(t)
    preload("res://records/harbour_floor_test.gd").new().run(t)
    var plan=g.L.HARBOUR.data
    var city=g.world.harbour
    for id in ["cafe","records","dispatch","Records_tower","Radiogram_House","Sunset_Lido","Zephyr_Hall"]:
        t.expect(city.has_node(NodePath(id)),"Godot built the authored "+id)
    var crown=-INF
    for mesh in city.get_node("Records_tower").get_children():
        crown=maxf(crown,mesh.get_aabb().end.y)
    t.expect(absf(crown-118.)<.2,"Physical 118 m Records crown")
    t.expect(g.nav.levels.lifts.size()==11 and g.nav.levels.HEIGHT==[0.,9.43,24.,36.],"Surveyed lift courts and four elevations")
    for lift in g.nav.levels.lifts:
        for floor in lift.levels: t.expect(g.nav.levels.walk.clear(lift.sill,floor),lift.name+" landing floor "+str(floor))
    for q in plan.quarters:
        for place in q.places:
            var p=place.at
            t.expect(g.nav.levels.walk.clear(Vector2(p.x,p.z),int(p.level)),place.name+" is on its surveyed floor")
    var stair=g.nav.levels.stairs[0]
    var index=g.nav.levels.lifts.size()
    var party="1"
    g.select(1,false)
    var foot=g.nav.levels.sill(index,0)
    var top=g.nav.levels.sill(index,1)
    t.expect(g.move_to(foot),"Walk to "+stair.name)
    t.until(func():return not g.people.aims.has(party),"Reach stair foot")
    t.expect(g.move_to(top,1,index),"Take "+stair.name)
    t.until(func():return g.people.trips.has(party) and g.people.trips[party].get("progress",0.)>.25,"Climb the actual flight")
    var before=g.people.nodes[party].position
    t.expect(g.apply_snapshot(JSON.parse_string(JSON.stringify(g.snapshot()))) and g.people.nodes[party].position.distance_to(before)<.1,"Resume partway up the stair")
    t.until(func():return not g.people.aims.has(party),"Reach upper landing")
    t.expect(g.people.layers[party]==1 and g.location(party).distance_to(top)<.1,"Arrive on the authored gallery")
    var library=index+plan.stairs.find_custom(func(f):return f.name=="Library stair")
    for source in [0,1]:
        var target=1-source
        var finish=g.nav.levels.sill(library,target)
        var halfway=g.nav.levels.sill(library,source).lerp(finish,.5)
        var old=g.snapshot()
        old.layout=5
        old.actors[party]=[halfway.x+5.,halfway.y]
        old.transit.layers[party]=source
        old.transit.rides[party]={"stage":"riding","lift":library,"source":source,"target":target,"progress":.5,"goal":[finish.x,finish.y]}
        t.expect(g.apply_snapshot(old) and g.location(party).distance_to(halfway)<.02,"Resume the moved Library stair on its treads")
        t.until(func():return not g.people.aims.has(party),"Finish the saved Library stair journey")
        t.expect(g.people.layers[party]==target and g.location(party).distance_to(finish)<.1,"Leave at the current Library stair landing")
    t.reset()
    g.select(-1,false)
    var completed=true
    for leg in [["sphere",0,1],["sphere",1,2],["sunset",3,2],["sunset",2,1],["sunset",1,0]]:
        var journey={"line":leg[0],"from":leg[1],"to":leg[2]}
        if not g.world.rail.book(g,journey):
            t.expect(false,"Route to "+str(leg))
            completed=false
            break
        if not t.until(func():return g.world.rail.tickets.has(party) and g.world.rail.tickets[party].on>=0,"All four board "+str(leg)):
            completed=false
            break
        if leg==["sphere",0,1]:
            var saved=JSON.parse_string(JSON.stringify(g.snapshot()))
            t.expect(g.apply_snapshot(saved) and g.world.rail.tickets[party].on>=0,"Resume on the Sphere Line")
        if not t.until(func():return g.world.rail.tickets.is_empty(),"Alight together at "+str(leg)):
            completed=false
            break
        var station=g.world.rail.services[leg[0]].stops[leg[2]]
        for i in 4:
            var id=str(i)
            t.expect(g.people.layers[id]==int(station.at.level) and g.location(id).distance_to(Vector2(station.at.x,station.at.z))<2.5,"Arrive at "+station.name+" "+id)
        for q in plan.quarters:
            if g.nav.levels.walk.region_at(Vector2(q.entry.x,q.entry.z)).id!=station.area: continue
            var destination=q.places[0].at
            t.expect(g.move_to(Vector2(destination.x,destination.z),int(destination.level)),"Walk from the station to "+q.landmark)
            t.until(func():return g.people.aims.is_empty(),"Walk the cell through "+q.name)
    t.expect(completed,"Circuit returns the squad to Civic Records")
    print("HARBOUR PLAN AND RAIL ", "PASS" if t.errors.is_empty() else str(t.errors))
