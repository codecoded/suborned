extends RefCounted

func check_routes(t):
    var g=t.g
    var nav=g.nav
    var changed=nav.levels.walk.fixtures
    # The final representable point below this patch's top edge still belongs to its last row.
    t.expect(changed.blocked(Vector2(-64.93751,5.4999995)) == changed.blocked(Vector2(-64.96,5.47)), "A robot sampling a footprint edge reads the last baked pixel")
    var old_waitress=Vector2(-75.65,-16.)
    var table=g.L.HARBOUR.data.cafeTables[0]
    var chair=table.chairs[0]
    var centre=g.L.place(g.L.PLAN.data.getaway)
    var points=[old_waitress,Vector2(table.x,table.z),Vector2(chair.x,chair.z),
        Vector2(centre.x,centre.z),Vector2(14.7,-13.),Vector2(14.7,-17.),Vector2(17.35,-35.65)]
    var hall=g.L.HARBOUR.data.ticketHall
    var desk=hall.fixtures.desk
    points.append(Vector2(hall.rect[0]+desk[0]+desk[2]*.5,hall.rect[1]+desk[1]+desk[3]*.5))
    for p in points:
        t.expect(changed.blocked(p) and not nav.clear(p) and nav.route(g.L.START[1],p).is_empty(),
            "Reject an order inside the actual street fitting at "+str(p))
    var wall=nav.rooms.cafe_shell.get_node("CornerCafe")
    var triangles=wall.mesh.generate_triangle_mesh()
    var a=Vector3(-76.3,.91,-16.)
    t.expect(not triangles.intersect_segment(wall.to_local(a),wall.to_local(a+Vector3.RIGHT*1.1)).is_empty(),
        "Counter collision test samples the rendered counter")
    for h in [.39,.59,1.41]:
        a=Vector3(-73.83,h,-15.)
        t.expect(triangles.intersect_segment(wall.to_local(a),wall.to_local(a-Vector3.RIGHT*1.15)).is_empty(),
            "Entrance is open at shin, rail and chest height")
    for p in [g.L.ANCHORS.waitress,nav.rooms.INSIDE.cafe_door,g.L.ANCHORS.car,g.L.ANCHORS.side]:
        var path=nav.route(g.L.START[1],p)
        t.expect(nav.clear(p) and not path.is_empty(),"Body-clear approach to "+str(p))
        var previous=g.L.START[1]
        for next in path:
            if not changed.open_span(previous,next):
                t.expect(false,"Path crosses a solid between grid points at "+str(next))
                break
            previous=next
    var save=g.snapshot()
    var old=save.duplicate(true)
    old.layout=12
    old.actors.waitress=[old_waitress.x,old_waitress.y]
    old.actors["0"]=[14.7,-13.]
    old.actors["2"]=old.actors["0"]
    old.aims["1"]=[14.45,-13.]
    t.expect(g.apply_snapshot(old) and g.location("waitress").is_equal_approx(g.L.ANCHORS.waitress)
        and nav.clear(g.location("0")) and g.location("0").distance_to(g.location("2"))>=.58 and g.people.aims.has("1") and nav.clear(g.people.aims["1"]),
        "Older occupied poses and the service pickup order recover on load")
    g.apply_snapshot(save)

func check_traffic(t):
    var g=t.g
    var host=Node3D.new()
    g.add_child(host)
    var traffic=preload("res://roadkit/traffic.gd").new()
    # Keep the production movement and meshes, isolate the strip from unrelated junction queues.
    var track={"tram":{"stops":[810.,840.],"z":1040.},"routes":[{
        "points":[[800.,1000.],[860.,1000.],[860.,1020.],[800.,1020.]],"vehicles":1}]}
    traffic.setup(host,track,[])
    var car=traffic.fleet[0]
    car.d=12.
    traffic.apply_pose(car,traffic.car_pose(car,car.d),Vector3.ZERO)
    traffic.index_vehicles()
    var box=traffic.stock[car.type]
    var pose=car.pose
    var side=pose*Vector2(box.end.x+.65,0.)
    var far_side=pose*Vector2(box.position.x-.65,0.)
    t.expect(not traffic.entering(side,far_side) and not traffic.entering(side,pose.origin),
        "Swept walker cannot tunnel through either side of a visible car")
    t.expect(traffic.entering(side,side+pose.y*1.5),"Walk alongside the parked body")
    var flank=pose*Vector2(box.end.x+.10,0.)
    t.expect(traffic.entering(flank,side) and not traffic.entering(flank,pose.origin),"An overlapping old pose can only walk out")
    var person=g.people.nodes["0"]
    var saved=person.position
    var crossing=pose*Vector2(0.,box.end.y+.99)
    person.position=Vector3(crossing.x,0.,crossing.y)
    var clear_all_ticks=true
    for i in 26:
        traffic.advance(.1,i*.1,g.people,Vector3.ZERO)
        if not traffic.space.pedestrian_step(crossing,crossing): clear_all_ticks=false
    t.expect(clear_all_ticks and car.d>12. and car.d<13. and car.speed==0.,
        "Car brakes for a stationary squad member between crossings and never covers their feet")
    person.position=saved
    for i in 30: traffic.advance(.1,3.+i*.1,g.people,Vector3.ZERO)
    t.expect(car.d>14.,"Car resumes after the pedestrian clears the lane")
    traffic.tram_wait=0.
    traffic.stop_index=0
    traffic.tram_direction=-1
    var nose=traffic.tram.position
    person.position=nose+Vector3(-traffic.tram_half-1.1,.15,0.)
    for i in 32: traffic.advance(.1,7.+i*.1,g.people,Vector3.ZERO)
    t.expect(traffic.tram.position.x>nose.x-1.05 and traffic.tram_speed==0.
        and traffic.space.pedestrian_step(g.people.point(person),g.people.point(person)),
        "Shuttle yields to a person outside the marked crossing")
    person.position=saved
    for i in 25: traffic.advance(.1,11.+i*.1,g.people,Vector3.ZERO)
    t.expect(traffic.tram.position.x<nose.x-2.,"Shuttle restarts once its path opens")
    var turn=preload("res://roadkit/traffic_space.gd").new()
    turn.add_person(Vector2(-2.9,2.9))
    t.expect(not turn.vehicle_step(Transform2D.IDENTITY,Transform2D(PI*.5,Vector2.ZERO),Rect2(-1.,-4.,2.,8.)),
        "Swept tail corners cannot turn through someone standing beside a bend")
    host.free()

func run(t):
    check_routes(t)
    check_traffic(t)
    print("HARBOUR OCCUPANCY ", "PASS" if t.errors.is_empty() else str(t.errors))
