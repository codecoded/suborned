extends SceneTree
## Run with the staged Records project and pass the output JSON path after --.
## Keep the actual paving faces under the equipment and its working rounds.
func _initialize():
    call_deferred("bake")

func bake():
    var layout=load("res://records/office_layout.gd")
    var neighbourhoods=[]
    for site in layout.Services.SITES.values():
        neighbourhoods.append(layout.Services.area(site).grow(3.))
    var routes=load("res://records/robot_rounds.gd").RUNS.map(func(run):return run[4])
    routes.append(layout.PLAN.data.patrol.map(func(p):return layout.point(p)))
    for stops in routes:
        var area=Rect2(stops[0],Vector2.ZERO)
        for p in stops:area=area.expand(p)
        neighbourhoods.append(area.grow(5.0))
    var city=load("res://records/harbour_city.scn").instantiate()
    root.add_child(city)
    var faces=[]
    for m in city.find_children("*","MeshInstance3D",true,false):
        var section=String(m.get_parent().name)
        if section not in ["sidewalk","carriageway"] and not String(m.name).begins_with("pavers_"):continue
        var box=m.global_transform*m.get_aabb()
        if box.end.y<-.3 or box.position.y>1.45:continue
        var surface=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
        var near=neighbourhoods.filter(func(r):return r.intersects(surface,true))
        if near.is_empty():continue
        var vertices=m.mesh.get_faces()
        for i in range(0,vertices.size(),3):
            var a=m.global_transform*vertices[i]
            var b=m.global_transform*vertices[i+1]
            var c=m.global_transform*vertices[i+2]
            if maxf(a.y,maxf(b.y,c.y))>1.46 or minf(a.y,minf(b.y,c.y))<-.31 or (c-a).cross(b-a).y<.0001:continue
            var flat=PackedVector2Array([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)])
            var bounds=Rect2(flat[0],Vector2.ZERO).expand(flat[1]).expand(flat[2])
            if not near.any(func(r):return r.intersects(bounds,true)):continue
            var row=[]
            for p in [a,b,c]:row.append_array([roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000)])
            faces.append(row)
    var areas=[]
    for r in neighbourhoods:
        areas.append([r.position.x,r.position.y,r.end.x,r.end.y])
    var output=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
    output.store_string(JSON.stringify({"faces":faces,"areas":areas})+"
")
    quit()
