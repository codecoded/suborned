extends RefCounted

const GARDENS = preload("res://records/harbour_gardens.gd")

func run(t):
    var harbour=t.g.world.harbour
    var walk=t.g.nav.levels.walk
    var border=t.g.L.HARBOUR.data.paving.cafeBorder
    for name in GARDENS.PLAN.data:
        var street=GARDENS.PLAN.data[name]
        var parent=harbour.get_node(NodePath(street.parent)) if street.has("parent") else harbour
        var patch=parent.get_node_or_null(NodePath(name))
        t.expect(patch is MeshInstance3D and patch.mesh.get_surface_count()==1 and
            patch.material_override==GARDENS.FINISH,"Batched botanical stock in "+name)
        for tree in street.get("trees",[]):
            var upstairs=tree[0]=="TerraceCarob"
            var at=Vector2(tree[1],tree[3])
            t.expect(not walk.clear(at,int(upstairs)),"Registered tree trunk in "+name)
            if upstairs: continue
            for loop in border.paths:
                for i in range(1,loop.size()):
                    var a=Vector2(loop[i-1][0],loop[i-1][1])
                    var b=Vector2(loop[i][0],loop[i][1])
                    var distance=Geometry2D.get_closest_point_to_segment(at,a,b).distance_to(at)
                    t.expect(distance>.91*tree[5]+border.width*.5,"Tree grate clears the walnut and its lights")
    t.expect(not walk.route(Vector2(-63.,-8.),Vector2(-60.,3.),0).is_empty(),
        "The cell can walk through the planted court to the compass")
