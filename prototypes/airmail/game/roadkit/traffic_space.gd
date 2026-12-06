extends RefCounted
# Physical footprints use the same origin and orientation as the rendered stock.
const BODY = .32
const BIN = 10.
var cars = {}
var people = {}

static func rect_for(near_mesh, far_mesh) -> Rect2:
    var bounds = near_mesh.get_aabb().merge(far_mesh.get_aabb())
    return Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)

static func key(p: Vector2) -> Vector2i:
    return Vector2i((p/BIN).floor())

static func insert(index, cell, item):
    if not index.has(cell): index[cell] = []
    index[cell].append(item)

func add_car(pose: Transform2D, rect: Rect2):
    var centred = rect.grow(BODY)
    var box = pose * centred
    var low = key(box.position)
    var high = key(box.end)
    var hull = [pose.affine_inverse(), centred]
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1): insert(cars,Vector2i(x,z),hull)

func add_person(at: Vector2, radius=BODY):
    insert(people,key(at),Vector3(at.x,at.y,radius))

static func depth(rect: Rect2, p: Vector2) -> float:
    # Negative within the coach. A body already overlapping after a load may move outwards.
    var edge = ((p-rect.get_center()).abs()-rect.size*.5)
    return maxf(edge.x,edge.y)

static func hits(rect: Rect2, a: Vector2, b: Vector2) -> bool:
    if rect.has_point(a):
        return depth(rect,b) <= depth(rect,a)+.000001
    var delta = b-a
    var first = 0.
    var last = 1.
    for axis in 2:
        if absf(delta[axis]) < .000001:
            if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]: return false
        else:
            var t0 = (rect.position[axis]-a[axis])/delta[axis]
            var t1 = (rect.end[axis]-a[axis])/delta[axis]
            first=maxf(first,minf(t0,t1))
            last=minf(last,maxf(t0,t1))
            if first>last: return false
    return true

func cells_clear(cell, a: Vector2, b: Vector2, extra: float) -> bool:
    var near = cars.get(cell)
    if near == null: return true
    for hull in near:
        var inverse: Transform2D = hull[0]
        if hits(hull[1].grow(extra), inverse*a, inverse*b): return false
    return true

func pedestrian_step(a: Vector2, b: Vector2, radius=BODY) -> bool:
    var margin = maxf(0.,radius-BODY)
    var low=key(a.min(b)-Vector2.ONE*margin)
    var high=key(a.max(b)+Vector2.ONE*margin)
    if low==high: return cells_clear(low,a,b,margin)
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1):
            if not cells_clear(Vector2i(x,z),a,b,margin): return false
    return true

func vehicle_step(before: Transform2D, after: Transform2D, rect: Rect2) -> bool:
    # Rotation can swing a rear corner onto the pavement. Bound its arc as well as the centre line.
    var angle = angle_difference(before.get_rotation(),after.get_rotation())
    var corner = maxf(rect.position.length(), rect.end.length())
    var box = (before*rect).merge(after*rect).grow(1.6+absf(angle)*corner)
    var low=key(box.position)
    var high=key(box.end)
    var old_inverse=before.affine_inverse()
    var new_inverse=after.affine_inverse()
    for x in range(low.x,high.x+1):
        for z in range(low.y,high.y+1):
            var near=people.get(Vector2i(x,z))
            if near==null: continue
            for foot in near:
                var at=Vector2(foot.x,foot.y)
                if not box.has_point(at): continue
                var n=maxi(1,ceili(absf(angle)/.14))
                var expanded=rect.grow(foot.z + corner*(1.-cos(angle/(2.*n))))
                var a=old_inverse*at
                for i in range(1,n+1):
                    var b=new_inverse*at if i==n else before.interpolate_with(after,float(i)/n).affine_inverse()*at
                    if hits(expanded,a,b): return false
                    a=b
    return true
