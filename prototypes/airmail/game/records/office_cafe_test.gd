extends RefCounted

func crossed(part, a, b):
    var hull = part.mesh.generate_triangle_mesh()
    return not hull.intersect_segment(part.to_local(a),part.to_local(b)).is_empty()

func run(t):
    var rooms = t.g.nav.rooms
    var room = rooms.cafe_shell
    var wall = room.get_node("CornerCafe")
    var pane = room.get_node("CornerCafeGlass")
    var door = rooms.CAFE_DOOR
    rooms.draw_for("")
    t.expect(room.is_visible_in_tree() and wall.visible and pane.visible,"The real café opens onto the pavement")
    for dz in [-.70,0.,.70]:
        var a = Vector3(door.x+.39,1.42,door.y+dz)
        var b = a-Vector3.RIGHT*.83
        t.expect(not crossed(wall,a,b) and not crossed(pane,a,b),"Clear café entry at "+str(dz))
    var view = Vector3(door.x+.38,1.51,door.y-2.62)
    t.expect(crossed(pane,view,view-Vector3.RIGHT*.80) and not crossed(wall,view,view-Vector3.RIGHT*.80),"Pavement sightline crosses glass and reaches the counter")
    rooms.draw_for("cafe_door")
    t.expect(room.is_visible_in_tree() and not rooms.architecture.get_node("cafe").visible,"Same room below the lifted café roof")
    rooms.draw_for("")
    var terrace = t.g.world.get_node("Café terrace furniture")
    var triangles = 0
    for counts in [["table",8,160],["chair",22,200],["parasol",4,225]]:
        var batch = terrace.get_node(counts[0]).multimesh
        var mesh = batch.mesh as ArrayMesh
        var n = mesh.surface_get_array_index_len(0)/3
        triangles += batch.instance_count*n
        t.expect(batch.instance_count==counts[1] and mesh.get_surface_count()==1 and n<=counts[2],"Terrace budget for "+counts[0])
    t.expect(triangles<=6500,"Fully occupied terrace furniture fits 6,500 triangles")
