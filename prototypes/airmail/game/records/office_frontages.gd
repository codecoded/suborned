extends RefCounted

const Flags=preload("res://records/office_flagships.gd")
var rows = {}
var palms = []

func add(bay,at,yaw,scale3):
    var cell = Vector2i(floori(at.x/64.),floori(at.z/64.))
    var key = [bay,cell]
    if not rows.has(key): rows[key] = []
    rows[key].append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(scale3),at))

func run(at, yaw, count, width, height, bay):
    var depth=Vector3.BACK.rotated(Vector3.UP,yaw)
    add(bay,at-depth*6.15,yaw,Vector3(count*width/30.,height/19.66,1.))

func build(w,nav,plan,parent):
    # Complete street walls backing the café and turning onto the garden row.
    run(Vector3(-104,0,6.5),PI*.5,5,6.,15.4,"BalconyBay")
    run(Vector3(-104,0,37.9),PI*.5,5,6.,24.1,"PortWindow")
    run(Vector3(-119,0,-8.1),PI,5,6.,15.4,"BalconyBay")
    run(Vector3(-104,0,-33.6),PI*.5,5,6.,15.9,"PortWindow")
    run(Vector3(-104,0,-68.),PI*.5,5,6.,26.4,"BalconyBay")
    run(Vector3(-119,0,-19.2),0.,5,6.,15.9,"PortWindow")
    run(Vector3(-60,0,-50.),0.,7,6.2,14.2,"BalconyBay")
    run(Vector3(-9.3,0,-63.),0.,3,6.,18.4,"PortWindow")
    run(Vector3(-74.,0,23.4),PI,6,6.,19.9,"PortWindow")
    run(Vector3(-19.,0,23.4),PI,6,6.,16.6,"BalconyBay")
    run(Vector3(32.,0,-19.),-PI*.5,5,6.,15.2,"PortWindow")
    for i in 8:
        palms.append(Vector3(-99.0,0,42.-i*9.25))
    for i in 5:
        palms.append(Vector3(-81.+i*8.2,0,-48.4))
    # The Unity parcels supply the orientation, footprint and use. Step long
    # residential plots into pavilions with a garden court between their ends.
    var skyline = w.finishes.skyline
    var shapes = ["Terrace","CivicFins","Lookout","StepSpire"]
    for i in plan.neighbourhood.size():
        var plot = plan.neighbourhood[i]
        var a = nav.point(plot.a)
        var b = nav.point(plot.b)
        var rect = Rect2(a.min(b),a.max(b)-a.min(b))
        var mid = rect.get_center()
        if mid.length()>630. or plot.use in ["square","civic","transport","rail","road","landmark"]: continue
        if plot.use in ["park","open","garden"]:
            var n = 4+floori(rect.get_area()/520.)
            for j in mini(36,n):
                var p = rect.position+rect.size*Vector2(.09+.82*fposmod(.31+j*.618,1.),.08+.84*fposmod(.47+j*.4142,1.))
                if p.distance_to(Vector2(-35,-10))>77.: palms.append(Vector3(p.x,0,p.y))
            continue
        var along_x = rect.size.x>rect.size.y
        var n = clampi(roundi(maxf(rect.size.x,rect.size.y)/25.),1,7)
        for j in n:
            var p = rect.position+rect.size*(Vector2((j+.5)/n,.46+.16*(j%2)) if along_x else Vector2(.47+.15*(j%2),(j+.5)/n))
            if Rect2(-102,-57,128,76).has_point(p): continue
            if Flags.SITES.has(plot.id) and p.distance_to(Flags.centre(plot))<38.: continue
            var shape = shapes[(i+j/2 as int)%shapes.size()]
            var mesh = w.library[shape]
            var box = mesh.get_aabb()
            var h = 17.+fmod(i*4.6+floori(j/2.)*6.9,24.)
            var sx = minf(rect.size.x*(.84/n if along_x else .65),27.)/box.size.x
            var sz = minf(rect.size.y*(.65 if along_x else .84/n),27.)/box.size.z
            add(shape,Vector3(p.x,-box.position.y*h/box.size.y,p.y),0.,Vector3(sx,h/box.size.y,sz))
    for p in palms: add("FanPalm",p,fposmod(p.x*.47,TAU),Vector3.ONE*(1.05+fposmod(p.z*.143,.52)))
    var bays=preload("res://roadkit/front_bays.glb").instantiate()
    var local_bays={"BalconyBay":bays.find_child("TerraceBay",true,false).mesh,"PortWindow":bays.find_child("WindowBay",true,false).mesh}
    bays.free()
    for key in rows:
        var name = key[0]
        var civic = w.heritage.meshes.has(name)
        var multi = MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = local_bays[name] if local_bays.has(name) else w.heritage.meshes[name] if civic else w.library[name]
        var instances = rows[key]
        multi.instance_count = instances.size()
        for i in instances.size(): multi.set_instance_transform(i,instances[i])
        var section = MultiMeshInstance3D.new()
        section.name = name
        section.multimesh = multi
        section.material_override = w.infrastructure.materials.hardware if local_bays.has(name) else w.heritage.stone if civic else skyline
        section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(section)
        if local_bays.has(name):
            section.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            var bounds=[]
            for t in instances: bounds.append(t*multi.mesh.get_aabb())
            w.occluders.append([section,bounds])
