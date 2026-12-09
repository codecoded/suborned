extends RefCounted

func skyline(t,g):
    var quarter = g.world.get_node("Outer Harbour")
    var count = 0
    for site in g.L.PLAN.data.landmarks:
        if site.mesh=="CrownMonument": continue
        var model = quarter.get_node_or_null(NodePath(site.id))
        t.expect(model is MeshInstance3D,"Surveyed skyline address "+site.id)
        if model==null: continue
        var box = model.transform*model.get_aabb()
        t.expect(absf(box.size.y-site.height)<.02 and
            Vector2(model.position.x,model.position.z).distance_to(Vector2(site.at[0],site.at[1]))<.005,
            "Authored skyline height and address "+site.id)
        t.expect(model.mesh.get_surface_count()==1 and model.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
            "One opaque skyline surface outside the street shadow pass "+site.id)
        count+=1
    var batches = quarter.find_children("*","MultiMeshInstance3D",false,false)
    var copies = 0
    for item in batches: copies += item.multimesh.instance_count
    t.expect(count==9 and batches.size()==6 and copies==18,"Survey monuments and instanced far shore")
    var env = g.world.find_children("*","WorldEnvironment",true,false)[0].environment
    t.expect(env.sky.sky_material.get_shader_parameter("orbits").get_width()==1024 and
        env.fog_depth_begin>=90. and env.fog_depth_end<g.camera.far,"Celestial atlas and clear foreground with a hazed horizon")

func run(t):
    var g=t.g
    preload("res://records/office_cafe_test.gd").new().run(t)
    preload("res://records/harbour_floor_test.gd").new().run(t)
    preload("res://records/harbour_garden_test.gd").new().run(t)
    var plan=g.L.HARBOUR.data
    var city=g.world.harbour
    var pavilion=city.get_node("tickets")
    var near_mesh=pavilion.get_node("BookingNear")
    var far_mesh=pavilion.get_node("BookingFar")
    lyric_marquee(t,g)
    public_lights(t,city)
    architecture_finishes(t,city,near_mesh,far_mesh)
    workroom_addresses(t,city,plan.towers)
    rolling_stock(t,g)
    skyline(t,g)
    t.expect(near_mesh.visibility_range_end==far_mesh.visibility_range_begin and near_mesh.material_override==far_mesh.material_override,"Meridian Tickets shares one finish across both ranges")
    for item in [[near_mesh,5100],[far_mesh,1500]]:
        var mesh=item[0].mesh
        t.expect(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)<=item[1]*3,"Ticket pavilion triangle and draw budget "+str(item[0].name))
        var murals=0
        for uv in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
            if uv.x<-.5: murals+=1
        t.expect(murals==12,"All three excursion enamels survive "+str(item[0].name))
    var craft=preload("res://records/public_craft.tres")
    for path in ["TerraceTiles","records/ArchiveFriezes","QuayWayfinding"]:
        var art=city.get_node_or_null(NodePath(path))
        t.expect(art!=null and art.mesh.get_surface_count()==1 and art.material_override==craft,
            "Public craft shares its opaque street atlas at "+path)
    for lod in [["DispatchNear",1550],["DispatchFar",650]]:
        var piece=g.nav.rooms.dispatch_room.get_node(NodePath(lod[0]))
        t.expect(piece.material_override==near_mesh.material_override and piece.mesh.get_surface_count()==1
            and piece.mesh.surface_get_array_index_len(0)<=3*lod[1],"Single shared city finish on "+piece.name)
    var archive=g.world.records_hall
    t.expect(archive.interior_root==g.world.reading_room and archive.lifts.size()==5 and archive.flights.size()==4,
        "The public reading room opens onto all four physical stair flights")
    t.expect(archive.materials.archive_print.get_shader_parameter("archive_light")==archive.materials.walnut.get_shader_parameter("archive_light"),
        "Printed fittings and walnut joinery use the same room light field")
    var walk=g.nav.levels.walk
    t.expect(absf(near_mesh.get_aabb().end.y-plan.ticketHall.height)<.015
        and absf(far_mesh.get_aabb().end.y-plan.ticketHall.height)<.015,"Clock crown holds its surveyed height at both LODs")
    var booking=Vector2(pavilion.position.x,pavilion.position.z)
    var staff=booking+Vector2(0,-1.11)
    var queue=booking+Vector2(0,1.0)
    var path=walk.route(queue,staff,0)
    t.expect(not path.is_empty() and Array(path).any(func(pt): return pt.x<booking.x-4.17),"Queue reaches the real clerk aisle through the west entrance")
    t.expect(not walk.clear(booking,0) and not walk.clear(booking+Vector2(0,-2.0),0),"Desk and shelves are solid")
    for offset in plan.ticketHall.posts:
        var at=g.L.rect(plan.ticketHall.rect).position+g.L.point(offset)
        t.expect(not walk.clear(at,0),"Ticket canopy post has ground clearance")
    var mast=plan.ticketHall.fixtures.clockMast
    var clock_at=g.L.rect(plan.ticketHall.rect).position+Vector2(mast[0]+mast[2]*.5,mast[1]+mast[3]*.5)
    t.expect(not walk.clear(clock_at,0),"Clock tower has its own ground footprint")
    var mounted=plan.ticketHall.courtMap
    var on_map=pavilion.position+Vector3(mounted[0],mounted[1],mounted[2]-.055)
    t.expect(g.ui.rail_map.hits_case(g,on_map+Vector3.FORWARD*2.,Vector3.BACK)
        and not g.ui.rail_map.hits_case(g,on_map+Vector3.BACK*2.,Vector3.FORWARD),"Map reads from the court side of its display case")
    g.ui.city_choice(2)
    t.expect(g.ui.rail_map.visible and g.ui.rail_map.PRINT==near_mesh.material_override.get_shader_parameter("passenger_map"),
        "City and rail opens the same network print as the station case")
    g.ui.rail_map.hide()
    var hull=near_mesh.mesh.generate_triangle_mesh()
    # Sight along the slit at multiple heights. An intersecting cornice breaks this line.
    var local_mast_x=clock_at.x-pavilion.position.x
    for piece in [hull,far_mesh.mesh.generate_triangle_mesh()]:
        for y in [3.07,3.21,3.37,3.51]:
            var gap=Vector3(local_mast_x,y,plan.ticketHall.rect[3]*.5+.065)
            t.expect(piece.intersect_segment(gap+Vector3.LEFT*.86,gap+Vector3.RIGHT*.86).is_empty(),
                "Daylight between clock fins and roof at "+str(y))
        for dx in [-.20,.11]:
            var lamp=Vector3(local_mast_x+dx,3.21,clock_at.y-pavilion.position.z+.262)
            var hit=piece.intersect_segment(lamp+Vector3.BACK,lamp+Vector3.FORWARD*.1)
            t.expect(not hit.is_empty() and hit.position.distance_to(lamp)<.008,"Front clock lens clears the opal cornice")
            var rear=Vector3(lamp.x,2.81,clock_at.y-pavilion.position.z-.262)
            hit=piece.intersect_segment(rear+Vector3.FORWARD*.14,rear+Vector3.BACK*.06)
            t.expect(not hit.is_empty() and hit.position.distance_to(rear)<.008,"Rear clock lens clears the saddle mounting plate")
    var ray_a=Vector3(-2.46,1.86,-.46)
    var ray_b=Vector3(-2.46,1.86,-1.48)
    t.expect(hull.intersect_segment(ray_a,ray_b).is_empty() and not hull.intersect_segment(ray_b,Vector3(-2.46,1.86,-2.13)).is_empty(),"Clerk-side view has real depth between the desk and cabinets")
    for id in ["cafe","records","dispatch","Records_tower","Radiogram_House","Sunset_Lido","Zephyr_Hall"]:
        t.expect(city.has_node(NodePath(id)),"Godot built the authored "+id)
    var crown=-INF
    for mesh in city.get_node("Records_tower").get_children():
        crown=maxf(crown,mesh.get_aabb().end.y)
    t.expect(absf(crown-118.)<.2,"Physical 118 m Records crown")
    t.expect(g.nav.levels.lifts.size()==10 and g.nav.levels.HEIGHT==[0.,9.43,24.,36.],"Ten lift courts and four elevations")
    t.expect(g.nav.clear(Vector2(-48.65,1.)) and g.world.infrastructure.hit(Vector3(-46.,32.,1.),Vector3.DOWN)==null,
        "The former Quay cabin and its upper landing are open to the booking court")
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
    t.expect(String(g.people.animations[party].current_animation).get_file()=="step_up" and g.people.motion.feet[party].active,
        "The gallery climb places both boots on the authored stair treads")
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
        old.transit.cars.insert(3,{"target":0,"y":0.,"dwell":0.})
        old.actors[party]=[halfway.x+5.,halfway.y]
        old.transit.layers[party]=source
        old.transit.rides[party]={"stage":"riding","lift":library+1,"source":source,"target":target,"progress":.5,"goal":[finish.x,finish.y]}
        t.expect(g.apply_snapshot(old) and g.location(party).distance_to(halfway)<.02,"Resume the moved Library stair on its treads")
        t.until(func():return not g.people.aims.has(party),"Finish the saved Library stair journey")
        t.expect(g.people.layers[party]==target and g.location(party).distance_to(finish)<.1,"Leave at the current Library stair landing")
    old_quay_journeys(t)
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

func lyric_marquee(t,g):
    var theatre=g.world.harbour.get_node("lyric")
    var near_mesh=theatre.find_child("MarqueeNear",true,false)
    var far_mesh=theatre.find_child("MarqueeFar",true,false)
    t.expect(near_mesh!=null and far_mesh!=null,"The Lyric has both marquee meshes on its own auditorium")
    if near_mesh==null or far_mesh==null: return
    t.expect(near_mesh.visibility_range_end==far_mesh.visibility_range_begin and near_mesh.custom_aabb==far_mesh.custom_aabb,
        "The blade and canopy change detail together")
    for lod in [[near_mesh,10000],[far_mesh,2450]]:
        t.expect(lod[0].mesh.get_surface_count()==1 and lod[0].mesh.surface_get_array_index_len(0)<=lod[1]*3
            and lod[0].material_override==near_mesh.material_override,"Lyric single-surface budget for "+str(lod[0].name))
    for tier in ["Near","Far"]:
        var trim=near_mesh if tier=="Near" else far_mesh
        var triangles=trim.mesh.surface_get_array_index_len(0)/3
        for piece in ["FoyerGlass","CanopyLeaves","Palace"]:
            var item=theatre.find_child(piece+tier,true,false)
            t.expect(item!=null and item.mesh.get_surface_count()==1 and item.material_override!=null
                and item.custom_aabb==near_mesh.custom_aabb and item.visibility_range_begin==trim.visibility_range_begin
                and item.visibility_range_end==trim.visibility_range_end,"Bounded cinema "+piece+tier)
            if item: triangles+=item.mesh.surface_get_array_index_len(0)/3
        t.expect(triangles<=(15300 if tier=="Near" else 5250),"Auditorium, lantern, fittings and canopy budget at "+tier)
        var crown=theatre.find_child("Palace"+tier,true,false)
        t.expect(crown!=null and crown.get_aabb().end.y>23.20,"The sculpted Lyric skyline survives at "+tier)
        var studio=g.world.harbour.get_node("lyric_studios/Stage fittings")
        var wing:MeshInstance3D=studio.get_node("Rehearsal"+tier)
        var pane:MeshInstance3D=studio.get_node("StudioGlass"+tier)
        t.expect(wing.get_aabb().end.y>=19.5 and wing.custom_aabb==pane.custom_aabb and
            wing.mesh.get_surface_count()==1 and pane.mesh.get_surface_count()==1 and
            wing.mesh.surface_get_array_index_len(0)+pane.mesh.surface_get_array_index_len(0)<=(9700 if tier=="Near" else 1850)*3,
            "The complete stage wing and its glazing stay bounded at "+tier)
        t.expect(wing.material_override==crown.material_override and pane.material_override==
            theatre.find_child("FoyerGlass"+tier,true,false).material_override,"Both elevations share the glass and stone stock")
        var surfaces=wing.mesh.surface_get_arrays(0)
        var chart_uv=surfaces[Mesh.ARRAY_CUSTOM0]
        var shared_light=wing.material_override.get_shader_parameter("baked_wall_irradiance")
        t.expect(shared_light!=null and shared_light.get_width()==1024 and
            shared_light==trim.material_override.get_shader_parameter("baked_wall_irradiance"),
            "The Lyric elevations share their baked light at "+tier)
        var underside_vertices=0
        if chart_uv is PackedFloat32Array and chart_uv.size()==2*surfaces[Mesh.ARRAY_VERTEX].size():
            for i in surfaces[Mesh.ARRAY_VERTEX].size():
                if floori(surfaces[Mesh.ARRAY_TEX_UV2][i].y*16.)!=16:continue
                if surfaces[Mesh.ARRAY_NORMAL][i].y<-.99 and chart_uv[2*i]>0. and chart_uv[2*i+1]>0.:
                    underside_vertices+=1
        t.expect(underside_vertices>=4,"Both detail levels keep the canopy underside in the light atlas at "+tier)
        t.expect(pane.get_aabb().end.y>19.7,"The rehearsal northlights retain their optical glazing at "+tier)
        lyric_stage_hardware(t,wing,pane,tier)
        if crown: lyric_rail_clearance(t,g,crown)
    for place in g.L.HARBOUR.data.outlooks:
        if place.name!="Lyric Stage Door":continue
        var view=place.camera
        var pavement=Vector2(view.focus[0],view.focus[2])-Vector2(34.89,-63.66)
        var clearance=pavement.dot(Vector2(-1.,-1.).normalized())-cos(deg_to_rad(view.pitch))*view.distance
        t.expect(clearance>.86 and view.minimumDistance<view.distance and view.distance<11.,
            "Turning around at the stage entrance keeps the inspection camera on the pavement")
    var entrance=Vector2(29.,-36.5)
    var wicket=Vector2(33.1,-36.6)
    var through=g.nav.route(entrance,wicket)
    t.expect(not through.is_empty() and through[-1].distance_to(wicket)<.6 and not g.nav.clear(Vector2(35.,-36.5)),
        "The street-side box office accepts a walk to its public face and blocks the counter")
    var visitors=g.people.district_crowds.matinee
    t.expect(visitors.legs.size()==visitors.STOPS.size() and visitors.batches.size()==visitors.WARDROBES.size(),
        "The matinee audience can reach its programme, box office and public doors")
    for stop in visitors.STOPS:
        t.expect(g.nav.clear(stop[0]),"Clear Lyric audience stop "+str(stop[0]))

func public_lights(t,city):
    var finish=preload("res://records/public_lights.tres")
    var optics=finish.get_shader_parameter("fixture_optics")
    t.expect(optics!=null and optics.get_width()==512,"The fitted lamps share a 512 px optics atlas")
    var awning=city.get_node("cafe/Awning downlights")
    t.expect(awning.material_override==finish and awning.multimesh.instance_count==5 and
        awning.multimesh.mesh.get_surface_count()==1,"Five café fittings use one opaque instanced mesh")
    var districts={}
    for mesh in city.find_children("opal_*","MeshInstance3D",true,false):
        var optic=mesh.material_override
        if mesh.get_parent().name=="records":
            t.expect(optic!=finish and optic is ShaderMaterial and optic.shader==finish.shader and optic.get_shader_parameter("fixture_optics")==optics,"Records has an independent relay on the shared optics atlas")
        elif optic!=finish: continue
        var uv=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
        if uv==null:continue
        for st in uv:
            if st.y>.51:
                districts[String(mesh.get_parent().name)]=true
                break
    for id in ["records","city","Radiogram_House","Sunset_Lido","Zephyr_Hall"]:
        t.expect(districts.has(id),"Glass and metal share an existing public light batch in "+id)

func lyric_stage_hardware(t,wing,pane,tier):
    var facing=Vector2(-1.,-1.).normalized()
    var across=Vector2(facing.y,-facing.x)
    var door=Vector2(34.89,-63.66)
    var plate=[-INF,-INF]
    var grip=[INF,INF]
    var highest=[-INF,-INF]
    var lights=[0,0]
    var sockets=[-1.29,-.66,0.,.66,1.29]
    var capped={}
    var mounted={}
    var bill_corners={}
    for mesh in [wing,pane]:
        var arrays=mesh.mesh.surface_get_arrays(0)
        var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
        var tags:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
        for i in verts.size():
            var stock=floori(tags[i].x*16.)
            if mesh==wing and stock==20:
                var uv:Vector2=arrays[Mesh.ARRAY_TEX_UV][i]
                var point:Vector3=wing.to_global(verts[i])
                var offset=Vector2(point.x,point.z)-door
                var wall=Vector3(offset.dot(across),point.y,offset.dot(facing))
                var corner=Vector3(lerpf(-1.28,1.28,uv.x),lerpf(7.39,4.45,uv.y),.362)
                if wall.distance_to(corner)<.025: bill_corners[Vector2i(uv.round())]=true
            if mesh==wing and floori(tags[i].y*16.)==14:
                var position=mesh.to_global(verts[i])
                var local=Vector2(position.x,position.z)-door
                var depth=local.dot(facing)-1.095
                var st:Vector2=arrays[Mesh.ARRAY_TEX_UV][i]
                if position.y>3.65 and position.y<3.85 and absf(depth)<.19:
                    for socket in sockets:
                        var radius=Vector2(local.dot(across)-socket,depth).length()
                        if st.y>.5 and radius>.10 and radius<.18:mounted[socket]=true
                        if st.y<.5 and st.x<.5 and radius<.018:capped[socket]=true
            var stage_glass=mesh==pane and floori(tags[i].y*16.)==6
            if stock!=16 and stock!=18 and not stage_glass: continue
            var world=mesh.to_global(verts[i])
            var delta=Vector2(world.x,world.z)-door
            if delta.length_squared()>2.25: continue
            var side=int(delta.dot(across)>0.)
            var depth=delta.dot(facing)
            if stage_glass: lights[side]+=1
            elif stock==16 and world.y<.46: plate[side]=maxf(plate[side],depth)
            elif stock==18:
                grip[side]=minf(grip[side],depth)
                highest[side]=maxf(highest[side],depth)
    t.expect(bill_corners.size()==4 and wing.material_override.get_shader_parameter("stage_playbill")!=null,
        "The outdoor playbill reads upright between the canopy and the muse at "+tier)
    t.expect(capped.size()==5 and mounted.size()==5,"Five closed lenses and five exposed sockets under the Lyric canopy at "+tier)
    for i in 2:
        t.expect(plate[i]>.64 and plate[i]<.69 and grip[i]<INF and grip[i]-plate[i]>.075
            and highest[i]-plate[i]>.145 and lights[i]>=3,
            "The Lyric stage leaf retains its separate glass, kick sheet and standing pull at "+tier)

func lyric_rail_clearance(t,g,crown):
    # Check the imported player mesh. The train overhangs the centreline around this curve.
    var curve=g.L.HARBOUR.data.rail[0].shape
    var smallest=INF
    for local in crown.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
        var pos=crown.to_global(local)
        if pos.y<21.5:continue
        var at=Vector2(pos.x,pos.z)
        for i in range(1,curve.size()):
            var a=curve[i-1];var b=curve[i]
            if absf(float(a[0])-pos.x)>10. or absf(float(a[1])-pos.z)>10.:continue
            smallest=minf(smallest,at.distance_to(Geometry2D.get_closest_point_to_segment(at,Vector2(a[0],a[1]),Vector2(b[0],b[1]))))
    t.expect(smallest>2.55 and smallest<INF,"Train clearance beside the actual high Lyric roof "+str(smallest))

func old_quay_journeys(t):
    var g=t.g
    for state in ["waiting","riding"]:
        t.reset()
        var saved=g.snapshot()
        saved.layout=6
        saved.transit.cars.insert(3,{"target":2,"y":18.,"dwell":0.})
        saved.actors["1"]=[-48.65,1.]
        saved.aims["1"]=[-36.,1.]
        saved.transit.goals["1"]=2
        saved.transit.rides["1"]={"stage":state,"lift":3,"source":0,"target":2,"goal":[-36.,1.]}
        var floor_index=0 if state=="waiting" else 2
        t.expect(g.apply_snapshot(saved) and g.people.layers["1"]==floor_index and g.nav.levels.walk.clear(g.location("1"),floor_index),
            "Place a former Quay lift passenger on the nearer usable floor")
        t.until(func():return not g.people.aims.has("1"),"Finish the saved order via the rebuilt concourse")
        t.expect(g.people.layers["1"]==2 and g.location("1").distance_to(Vector2(-36.,1.))<.1,"Reach the original destination")

func workroom_addresses(t,city,lots):
    var expected={}
    for lot in lots:
        if lot.has("workroom"): expected[String(lot.name).replace(" ","_")]=lot.workroom
    var placed={}
    var ordinary=true
    var clay_frontages={}
    for node in city.find_children("tower_*","MeshInstance3D",true,false):
        var room=expected.get(String(node.get_parent().name))
        var material=node.get_active_material(0)
        if material.shader==preload("res://records/quay_facing.gdshader") and material.get_shader_parameter("shell"):
            clay_frontages[String(node.get_parent().name)]=true
            t.expect(material.get_shader_parameter("exchange_ironspot")==preload("res://records/quay_ironspot.webp"),
                "The exchange uses the fired clay specimen")
            t.expect(material.get_shader_parameter("fitting_print")==preload("res://records/quay_transfers.webp")
                    and material.get_shader_parameter("fitting_light")==preload("res://records/quay_fitting_light.webp"),
                "Printed exchange fittings use the matching task-light and contact bake")
        var origin=material.get_shader_parameter("workroom_origin")
        if room==null:
            if origin!=null and origin.w>=0.: ordinary=false
        elif origin!=null and int(origin.w)==int(room.tile):
            var key=material.get_shader_parameter("workroom_key")
            var centre=Vector3(origin.x,origin.y,origin.z)
            if key==Vector2(room.suite,room.floor) and window_at_address(node,key,centre):
                placed[room.name]=true
    t.expect(ordinary and placed.size()==expected.size() and placed.size()==3,
        "The three machine rooms each occupy their named suite and ordinary towers use the window kit")
    t.expect(clay_frontages.size()==1 and clay_frontages.has("quay_house"),"Only the Quay Exchange shell receives terracotta")

func window_at_address(node,key,centre):
    if not (node.global_transform*node.get_aabb()).grow(.15).has_point(centre): return false
    var a=node.mesh.surface_get_arrays(0)
    var vertices=a[Mesh.ARRAY_VERTEX]
    var uv=a[Mesh.ARRAY_TEX_UV]
    var idx=a[Mesh.ARRAY_INDEX]
    var wanted=Vector2(3.*key.x-fposmod(key.y,3.)+1.5,key.y+.52)/Vector2(4.,2.)
    for k in range(0,idx.size(),3):
        var p=uv[idx[k]]
        var target=wanted
        if p.x<-.5: target.x=-1.-target.x
        if p.y<-.5: target.y=-1.-target.y
        var b=uv[idx[k+1]]-p
        var c=uv[idx[k+2]]-p
        var det=b.cross(c)
        if absf(det)<.0001: continue
        var u=(target-p).cross(c)/det
        var v=b.cross(target-p)/det
        if u<0. or v<0. or u+v>1.: continue
        var hit=vertices[idx[k]]*(1.-u-v)+vertices[idx[k+1]]*u+vertices[idx[k+2]]*v
        if node.to_global(hit).distance_to(centre)<.15: return true
    return false

func architecture_finishes(t,city,near_mesh,far_mesh):
    var wall=preload("res://records/architectural_wall.tres")
    var portal=city.get_node("records/solid_-1_-1").material_override
    var colour=preload("res://records/architectural_colour.jpg")
    var relief=preload("res://records/architectural_finishes.png")
    t.expect(colour.get_size()==Vector2(2048,2048) and relief.get_size()==Vector2(1024,1024),
        "Harbour preserves twice the linear resolution for the mineral colour")
    for material in [wall,portal,near_mesh.material_override,preload("res://records/transit_trim.tres")]:
        t.expect(material.get_shader_parameter("architectural_colour")==colour
            and material.get_shader_parameter("architectural_sheet")==relief,
            "Wall, porch, ticket pavilion and rail trim share both physical facing maps")
    var porch_map=portal.get_shader_parameter("porch_irradiance")
    t.expect(porch_map!=null and porch_map.get_width()==256 and portal.get_shader_parameter("porch_origin").y>0.
        and wall.get_shader_parameter("porch_irradiance")==null,"Only the Records porch uses its depth-registered light bake")
    for site in ["exchange","Garden_Row","Records_tower","Radiogram_House","Zephyr_Hall"]:
        var treated=false
        for node in city.get_node(NodePath(site)).get_children():
            var m=node.get_active_material(0)
            if not m is ShaderMaterial or m.shader!=wall.shader: continue
            for c in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
                var packed=roundi(c.a*255.)
                if packed<224 and packed%32<30:
                    treated=true
                    break
            if treated: break
        t.expect(treated,"Authored surface finish and baked shelter at "+site)
    var hands={}
    for uv in near_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
        var k=floori(uv.x*16.)
        if k==13 or k==14: hands[Vector2i(k,int(uv.y>.5))]=true
    t.expect(hands.size()==4,"Both close clock faces have raised hour and minute hands")
    var distant_ink=false
    for uv in far_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
        if floori(uv.x*16.)==6: distant_ink=true
    t.expect(distant_ink,"The distant clock retains the civil-time dial")
    t.g.world.set_station_clock(195)
    var direction=near_mesh.material_override.get_shader_parameter("clock_hands")
    t.expect(absf(direction.z-1.)<.001 and absf(direction.w)<.001 and direction.y<0.,"The minute and hour hands show 03:15 together")
    t.g.world.set_station_clock(t.g.mission.civil_minute())

func rolling_stock(t,g):
    var rail=g.world.rail
    var train=rail.trains[0]
    var original_time=rail.last_time
    var camera_transform=g.camera.global_transform
    rail.advance(2.8)
    g.camera.global_position=train.cars[1].position+Vector3(-8,3,8)
    rail.advance(2.8)
    t.expect(train.tier==0 and train.doors[0][0].position.distance_to(train.doors[0][1].position)>2.25,
        "The two leaves clear the platform doorway at Clock Hall")
    rail.advance(16.)
    g.camera.global_position=train.cars[1].position+Vector3(-8,3,8)
    rail.advance(16.)
    t.expect(is_equal_approx(train.doors[0][0].position.distance_to(train.doors[0][1].position),.8),
        "The sliding leaves meet before the train takes the curve")
    for i in 2:
        t.expect(train.joints[0][i].position.is_equal_approx(train.cars[i].position.lerp(train.cars[i+1].position,.5)),
            "Both bellows follow the adjacent coaches around the bend")
    var middle_distance=g.camera.get_viewport().get_visible_rect().size.y*3.75/(2.*tan(deg_to_rad(g.camera.fov)*.5)*32.)
    t.expect(absf(train.glass.get_shader_parameter("door_travel"))<.01,"Door glazing closes with the metal leaves")
    g.camera.global_position=train.cars[1].position+Vector3(middle_distance,0,0)
    rail.advance(16.)
    t.expect(train.tier==1 and train.groups[1].all(func(n):return n.visible)
        and train.groups[0].all(func(n):return not n.visible) and train.joints[1].size()==2,
        "The middle train retains moving doors and gangways in a single opaque pass")
    g.camera.global_position=train.cars[1].position+Vector3(0,0,maxf(400.,middle_distance*6.))
    rail.advance(16.)
    var distant_count=0
    var triangles=0
    for part in train.groups[2]:
        for mesh in part.get_children():
            distant_count+=1
            triangles+=mesh.mesh.surface_get_array_index_len(0)/3
    t.expect(train.tier==2 and train.groups[2].all(func(n):return n.visible)
        and train.groups[0].all(func(n):return not n.visible) and train.joints[0].all(func(n):return not n.visible) and train.joints[1].all(func(n):return not n.visible)
        and distant_count==5 and triangles<=400,"A skyline train uses five simplified opaque pieces")
    t.expect(rail.board_finish.get_shader_parameter("clock_hands")==preload("res://records/meridian_tickets.tres").get_shader_parameter("clock_hands"),
        "The platform dials show Meridian civic time")
    g.camera.global_transform=camera_transform
    rail.advance(original_time)
