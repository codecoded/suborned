extends RefCounted

const P=preload("res://records/records_plan.gd")
const Picks=preload("res://records/records_pick.gd")

func run(t):
    var g=t.g
    t.reset()
    var levels=g.nav.levels
    var agent="0"
    g.select(0,false)
    var outside=g.location("1")
    var lens=g.camera
    var at=g.people.nodes[agent]
    var base=g.L.Rooms.INSIDE.records_door
    var archive=g.world.records_hall
    for panel_path in ["East reading room wall/records_wall_paint","Landing 5/Recessed card index/records_wall_paper"]:
        var panel=archive.interior_root.get_node_or_null(NodePath(panel_path))
        var finish=panel.get_active_material(0) if panel is MeshInstance3D else null
        t.expect(finish is ShaderMaterial and finish.get_shader_parameter("stock_colour")==preload("res://interiors/wallcovering_colour.webp")
            and finish.get_shader_parameter("joint_metres")==Vector2.ZERO,"Interior wall finish at "+panel_path)
    at.position=g.people.place(g.L.Rooms.OUTSIDE.records_door)
    g.approach("records_door")
    t.until(func(): return not g.people.aims.has(agent),"Walk through actual front leaves")
    t.expect(P.RECEPTION.has_point(g.location(agent)),"Reception lies behind the public door")
    t.expect(not g.move_to(Picks.LAND,P.STUDY),"A staffed wicket bars the index stair")
    g.mission.heard_from.guard="waitress"
    g.mission.front_method="legacy"
    g.sync_access()
    for i in 4:
        var f=P.flights()[i]
        t.expect(g.nav.levels.walk.clear(P.lane_position(i,false),int(f.a.level)) and g.nav.levels.walk.clear(P.lane_position(i,true),int(f.b.level)),"Walkable ends of Records stair flight "+str(i+1))
        t.expect(absf((P.floor_y(f.b.level)-P.floor_y(f.a.level))/13.-.167)<.001,"Thirteen equal Records risers per flight")
    for occupied in [P.TABLE.get_center(),P.READER_CHAIR.get_center(),Vector2(2.4,-10.2),Vector2(2.19,-10.72)]:
        t.expect(not g.nav.clear(occupied),"The reader, seat and staffed enquiry counter reserve their footprints at "+str(occupied))
    t.expect(g.nav.clear(Vector2(0,-11.5)),"Clear aisle between the optical desk and enquiries")
    t.expect(g.move_to(Vector2(-1.,-13.43),P.STUDY),"Issue reading room to index order")
    if t.until(func(): return g.people.trips.get(agent,{}).get("stage")=="riding","Reach the west stair"):
        var saved=JSON.parse_string(JSON.stringify(g.snapshot()))
        var pose=at.position
        t.expect(g.apply_snapshot(saved) and at.position.distance_to(pose)<.015,"Restore a moving operative on the same flight")
    t.until(func(): return g.people.layers[agent]==P.STUDY and not g.people.aims.has(agent),"Complete both flights to the index")
    g.camera_at(1.)
    t.expect(absf(at.position.y-5.115)<.04 and absf(g.camera_height-at.position.y)<.08 and g.world.records_hall.inside,"Camera follows the operative to the index")
    t.expect(g.world.records_hall.lifts[P.STUDY].visible and g.world.harbour.get_node("records_rear").visible,"Playable gallery is visible below the staff passage")
    var ledger_origin=Vector3(1.16,P.floor_y(P.STUDY)+2.4,-14.18)
    var ledger=Picks.target(g,ledger_origin,Vector3.DOWN)
    t.expect(ledger.get("kind")=="register","Read the physical index ledger at its counter")
    if ledger.get("kind")=="register": Picks.click(g,ledger)
    t.until(func(): return g.mission.index_consulted,"Read the ledger after the operative arrives")
    t.expect(g.mission.has_file("councillor") and "councillor" in g.mission.file_ids() and "councillor" not in g.mission.met and g.mission.known.is_empty(),"An archive lead identifies Popovic without a personal introduction")
    var upper_mid=P.lane_position(2,false).lerp(P.lane_position(2,true),.49)
    var upper_target=Vector3(upper_mid.x,(P.floor_y(5)+P.floor_y(6))*.5,upper_mid.y)
    var pick=Picks.target(g,upper_target+Vector3.UP*2.,Vector3.DOWN)
    t.expect(pick.get("kind")=="stair" and pick.get("level")==P.STAFF,"Point and click on physical upper treads")
    t.expect(g.move_to(P.SILL,P.STAFF),"Point and click to the staff passage")
    t.until(func(): return g.people.layers[agent]==P.STAFF and not g.people.aims.has(agent),"Complete the upper return flights and passage")
    var door_index=levels.lifts.size()+levels.stairs.size()-1
    t.expect(g.move_to(P.DECK,1,door_index),"Order through the west door onto the city skywalk")
    t.until(func(): return g.people.layers[agent]==1 and not g.people.aims.has(agent),"Reach the actual city skywalk")
    g.mission.heard_from.erase("guard")
    g.sync_access()
    t.expect(not g.move_to(P.SILL,P.STAFF,door_index),"A visitor on the skywalk needs an introduction")
    g.mission.heard_from.guard="waitress"
    g.sync_access()
    t.expect(g.move_to(P.SILL,P.STAFF,door_index),"Arthur's introduction opens the skywalk entrance")
    t.until(func(): return g.people.layers[agent]==P.STAFF and not g.people.aims.has(agent),"Return through west door")
    g.mission.heard_from.erase("guard")
    g.sync_access()
    t.expect(g.move_to(base),"An operative upstairs can still leave via the public entrance")
    t.until(func(): return g.people.layers[agent]==0 and not g.people.aims.has(agent),"Descend four flights and pass the wicket")
    t.expect(g.location("1").is_equal_approx(outside),"Another operative can stay on the street throughout")
    var old=g.snapshot()
    old.layout=14
    old.actors[agent]=[.3,-4.5]
    g.apply_snapshot(old)
    t.expect(P.RECEPTION.has_point(g.location(agent)) and old.actors[agent]==[.3,-4.5],"A layout-14 reception save moves behind the actual door")
    g.follow=true
    g.select(1,false)
    g.camera_at(1.)
    t.expect(not g.world.records_hall.inside and g.world.harbour.get_node("records_roof").visible,"Exterior returns when selection moves to the street")
    t.reset()
