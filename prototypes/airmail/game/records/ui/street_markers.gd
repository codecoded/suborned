extends RefCounted

const S = preload("res://records/ui/field_style.gd")
var g
var tags = {}
var rings = []
var clock = 0.
var showing = false

func setup(game):
    g = game
    g.ring.layers = g.ui.drone.Optics.SQUAD_LAYER
    g.destination.layers = g.ring.layers
    g.hover.layers = g.ring.layers
    rings.append(g.ring)
    for i in range(1,4):
        var ring = g.ring.duplicate()
        g.add_child(ring)
        rings.append(ring)
    for id in g.L.CAST + g.L.Rooms.DOORS.keys() + g.nav.controls.keys()+["car"]+g.fire.targets.POSTS.keys():
        var tag = Label3D.new()
        tag.layers = g.ring.layers
        tag.font = S.HEAVY
        tag.font_size = 32
        tag.pixel_size = .0095
        tag.outline_size = 7
        tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        tag.modulate = S.IVORY
        tag.hide()
        g.add_child(tag)
        tags[id] = tag

func point(id):
    if id in g.people.nodes and g.contact_marker(id)==g.location(id):
        return g.people.nodes[id].position
    return g.people.place(g.contact_marker(id))

func update(dt):
    for i in rings.size():
        var member = g.people.nodes[str(i)]
        var ring = rings[i]
        ring.visible = g.fire.alive(str(i)) and member.visible and (g.all_selected or g.active==i)
        if ring.visible: ring.position = member.position+Vector3.UP*.048
    var scan = g.ui.scan_visible()
    if not scan:
        if showing:
            for label in tags.values(): label.hide()
        showing = false
        return
    clock -= dt
    if showing and clock>0.:
        for id in g.L.CAST:
            if tags[id].visible: tags[id].position = point(id)+Vector3.UP*2.18
        return
    showing = true
    clock = .12
    var candidates = []
    for id in tags:
        tags[id].hide()
        if id=="councillor" and g.mission.phase not in ["meet","escort"]: continue
        if not g.fire.alive(id): continue
        if id in g.fire.targets.POSTS and not g.fire.crew.hostile(id): continue
        var at = point(id)+Vector3.UP*2.18
        if not g.camera.is_position_in_frustum(at): continue
        var depth = g.camera.position.distance_squared_to(at)
        if depth<=52.*52.: candidates.append([depth,id,at])
    candidates.sort_custom(func(a,b): return a[0]<b[0])
    var occupied = []
    for item in candidates:
        var pos = g.camera.unproject_position(item[2])
        var area = Rect2(pos-Vector2(65,12),Vector2(130,24))
        if occupied.any(func(other): return other.intersects(area)): continue
        var tag = tags[item[1]]
        tag.position = item[2]
        tag.text = g.ui.orders.title_for(item[1])
        tag.show()
        occupied.append(area)
        if occupied.size()==6: break
