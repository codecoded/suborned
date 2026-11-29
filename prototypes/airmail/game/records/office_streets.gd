extends RefCounted

const Build = preload("res://court_builder.gd")
var sky_line = Curve3D.new()
var train = []
var lamps = {}

func build(w,nav):
    var plan = nav.PLAN.data
    var square = w.group("Fountain Square and Orbit Walk")
    w.heritage.place(square,"AtomFountain",nav.place(plan.fountain))
    var tables = nav.tables.map(func(p): return Vector3(p.x,0,p.y))
    w.heritage.row(square,"TulipTable",tables,PI*.5)
    w.heritage.row(square,"Parasol",tables)
    for pair in [["PlazaLamp","lamps"],["Cypress","cypress"],["FlowerTrough","troughs"]]:
        w.heritage.row(square,pair[0],(nav.lamps if pair[1]=="lamps" else nav.troughs if pair[1]=="troughs" else plan[pair[1]]).map(func(p): return nav.place(p)))
    for x in [-5.56,5.57]:
        w.model(square,w.library["Bench_L1"],Vector3(x,0,-1.98))
    w.model(square,w.library["LetterBox_L1"],Vector3(-12.6,0,-26.8),Vector3.ONE*.88,PI*.5)
    w.model(square,w.library["ParcelTrolley_L1"],Vector3(-12.36,0,-32.81),Vector3.ONE*.83,PI*.34)
    for at in [Vector3(-81.9,0,2.9),Vector3(-82.7,0,-32.5),Vector3(-69.5,0,-26.7),Vector3(-56.3,0,-26.7)]:
        var palm = w.PALM.instantiate()
        square.add_child(palm)
        palm.position = at
        palm.scale = Vector3.ONE*.84
    var outdoor = Build.new(square,w.finishes)
    var beds = []
    for bed in nav.beds:
        plant(outdoor,bed)
        var bounds = Rect2(bed[0],Vector2.ZERO)
        for p in bed: bounds = bounds.expand(p)
        # Beds are narrow and curved. Follow their edging with mixed clumps, keeping
        # crowns and flowers inside the kerb and the original collision polygon.
        plant_clumps(bed,bounds,beds)
    # Ground contact is baked into the paving. Sub-metre blossoms share one colour pass.
    w.heritage.instances(square,"TerracePlanting",beds,false)
    for sign_at in [Vector3(-34.25,0,-16.65),Vector3(-18.65,0,-11.32)]:
        outdoor.beam(sign_at,sign_at+Vector3.UP*2.08,.055,"brass")
        outdoor.box(sign_at+Vector3.UP*1.93,Vector3(.11,.36,1.97),"teal")
        w.letter(square,"ORBIT WALK",sign_at+Vector3(.066,1.93,0),.19,"#ffedcf",PI*.5)
        w.letter(square,"ORBIT WALK",sign_at+Vector3(-.066,1.93,0),.19,"#ffedcf",-PI*.5)
    outdoor.finish(["stone"])
    var district = w.group("Harbour skyline and streets")
    landmarks(w,nav,plan,district)
    preload("res://records/office_flagships.gd").new().build(w,plan,district)
    preload("res://records/office_frontages.gd").new().build(w,nav,plan,district)
    var public_works = Build.new(district,w.finishes)
    for p in plan.rail: sky_line.add_point(nav.place(p,24.))
    for i in range(1,sky_line.point_count):
        var a = sky_line.get_point_position(i-1)
        var b = sky_line.get_point_position(i)
        var delta = b-a
        public_works.box((a+b)*.5-Vector3.UP*.68,Vector3(3.35,1.36,delta.length()),"ivory",atan2(delta.x,delta.z))
        var count = ceili(delta.length()/35.)
        for j in count:
            var at = a.lerp(b,float(j)/count)
            public_works.box(at-Vector3.UP*12.55,Vector3(1.58,23.4,1.58),"stone")
    public_works.finish()
    for piece in ["RailHead","RailCoach","RailCoach"]:
        if w.library.has(piece): train.append(w.model(district,w.library[piece],Vector3.ZERO,Vector3.ONE,0,w.finishes.skyline))
    equipment(w,nav,plan)

func plant_clumps(bed, bounds, beds):
    var row = 0
    var z = bounds.position.y+.20
    while z<bounds.end.y:
        var x = bounds.position.x+.20+.37*(row%2)
        while x<bounds.end.x:
            var at = Vector2(x,z)
            if Geometry2D.is_point_in_polygon(at,bed):
                var clearance = INF
                var along = Vector2.RIGHT
                for i in bed.size():
                    var edge = bed[i]-bed[i-1]
                    var gap=at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,bed[i-1],bed[i]))
                    if gap < clearance:
                        clearance=gap
                        along=edge.normalized()
                if clearance > .10*.10:
                    var spread=clampf(sqrt(clearance)*2.3,.48,1.07)
                    var variation=.5+.5*sin(x*1.7+z*2.27)
                    var height=.66+.43*variation
                    var base=Vector3(x,.30,z)
                    var facing=Basis(Vector3.UP,-along.angle()+.25*sin(x+z))
                    beds.append(Transform3D(facing.scaled_local(Vector3(spread,height,spread)),base))
            x += .76
        z += .65
        row += 1

func plant(b,poly):
    var top = b.tool("foliage")
    var indices = Geometry2D.triangulate_polygon(poly)
    for i in range(0,indices.size(),3):
        for j in [0,1,2]:
            var p = poly[indices[i+j]]
            top.set_normal(Vector3.UP)
            top.set_uv(p*.25)
            top.add_vertex(Vector3(p.x,.30,p.y))
    for i in poly.size():
        var p = poly[i-1]
        var q = poly[i]
        var a = Vector3(p.x,.16,p.y)
        var c = Vector3(q.x,.16,q.y)
        b.box((a+c)*.5,Vector3(.094,.32,p.distance_to(q)+.012),"stone",atan2(q.x-p.x,q.y-p.y))

func landmarks(w,nav,plan,parent):
    for item in plan.landmarks:
        var piece = item.mesh
        if piece=="Planetarium": continue # Placed with the authored flagships.
        var asset = w.heritage.meshes.get(piece,w.library.get(piece))
        var bounds = asset.get_aabb()
        var scale3 = Vector3.ONE*item.height/bounds.size.y
        var at = nav.place(item.at,-bounds.position.y*scale3.y)
        var angle = deg_to_rad(item.yaw)
        var landmark
        if w.heritage.meshes.has(piece):
            landmark = w.heritage.place(parent,piece,at,angle,scale3,false)
        else:
            landmark = w.model(parent,asset,at,scale3,angle,w.finishes.skyline)
            landmark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        landmark.name = item.name
    w.heritage.place(parent,"CornerTurret",Vector3(-110,0,-63),.35,Vector3.ONE*.78,false)

func equipment(w,nav,plan):
    var group = w.group("Civic watch and control posts")
    w.heritage.place(group,"CivicCabinet",nav.place(plan.cabinet),PI*.5)
    w.heritage.place(group,"SquareMast",nav.place(plan.squareMast))
    for key in plan.cameras:
        var post = plan.cameras[key]
        var direction = nav.point(post.target)-nav.point(post.at)
        w.heritage.place(group,"PoleCamera",nav.place(post.at),atan2(direction.x,direction.y))
    var blink = w.paint("circuit_lamp","#69c5ad",.08,.30)
    blink.emission_enabled = true
    blink.emission = Color("#98edd6")
    var lens = SphereMesh.new()
    lens.radius = .112
    lens.height = .224
    lens.radial_segments = 8
    lens.rings = 3
    var stations = {"cabinet":plan.cameras.entrance.at,"bay_panel":plan.cameras.pickup.at,"square_panel":plan.squareMast}
    for id in stations:
        lamps[id] = w.model(group,lens,nav.place(stations[id],2.14)+Vector3(.15,0,.2),Vector3.ONE,0,blink)

func advance(t):
    var span = sky_line.get_baked_length()
    if span <= 0.: return
    for i in train.size():
        var offset = fposmod(t*12.+289.-17.6*i,2.*span)
        var p = pingpong(offset,span)
        var at = sky_line.sample_baked(p)
        var dir = sky_line.sample_baked(clampf(p+1.,0.,span))-sky_line.sample_baked(maxf(p-1.,0.))
        train[i].position = at
        train[i].rotation.y = atan2(dir.x,dir.z)+(PI if offset>span else 0.)

func observe(nav,story,person):
    if nav.rooms.at_room(person) != "": return
    var cameras = nav.PLAN.data.cameras
    for key in cameras:
        var station = "cabinet" if key == "entrance" else "bay_panel"
        if story.held.get(station,false) or station in story.recorded_at: continue
        var circuit = cameras[key]
        var look = nav.point(circuit.target)-nav.point(circuit.at)
        var delta = person-nav.point(circuit.at)
        var depth = delta.dot(look.normalized())
        if depth <= 0. or depth >= circuit.reach: continue
        if absf(delta.cross(look.normalized())) < circuit.half_width*depth/circuit.reach:
            story.recorded_at.append(station)
            story.remember("The Records operator logged Popovic at the public steps." if key == "entrance" else "The bay operator logged Popovic beside the official car.")
    if not story.held.get("square_panel",false) and "square_panel" not in story.recorded_at:
        var square_view = person-nav.point(nav.PLAN.data.squareMast)
        if square_view.x>0. and square_view.x<17. and absf(square_view.y)<.65*square_view.x:
            story.recorded_at.append("square_panel")
            story.remember("The square operator entered Popovic in the Fountain Quay log.")
