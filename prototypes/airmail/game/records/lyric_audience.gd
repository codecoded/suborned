extends RefCounted
# A small circulating matinee audience. Two local wardrobe batches share the city's baked poses.
const BOX_CENTRE = Vector2(38.,-26.)
const PATRONS = 6
# Street, west steps, programme, counter, entrance, south steps and the walk back.
# Each held stop includes its duration and the direction the patron faces.
const STOPS = [
    [Vector2(28.5,-27.65),0.,0.], [Vector2(32.55,-27.65),2.5,PI],
    [Vector2(37.60,-27.78),4.,PI], [Vector2(42.53,-28.70),2.2,PI],
    [Vector2(46.18,-28.72),3.2,PI], [Vector2(45.,-25.4),0.,0.],
    [Vector2(45.,-21.3),0.,0.], [Vector2(36.8,-20.1),0.,0.], [Vector2(28.7,-24.1),0.,0.]
]
var legs = []
var batches = []
var period = 0.

func build(host,paint,outfits,nav):
    for i in STOPS.size():
        var dest = STOPS[(i+1)%STOPS.size()]
        var line = Curve2D.new()
        line.add_point(STOPS[i][0])
        var trail = nav.route(STOPS[i][0],dest[0])
        if trail.is_empty() or trail[-1].distance_to(dest[0])>.6:
            push_error("Lyric public walk is disconnected at stop %d" % i)
            legs.clear()
            return
        for p in trail:
            if line.get_point_position(line.point_count-1).distance_squared_to(p)>.0001:
                line.add_point(p)
        var length = line.get_baked_length()
        var travel = length/1.15
        legs.append({"curve":line,"length":length,"travel":travel,"start":period,"hold":dest[1],"facing":dest[2]})
        period+=travel+dest[1]
    for i in 2:
        var mm = MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_custom_data=true
        mm.mesh=outfits[i].mesh
        mm.instance_count=PATRONS/2
        mm.custom_aabb=AABB(Vector3(-12.,-.1,-5.),Vector3(23.,3.2,13.))
        var batch=MultiMeshInstance3D.new()
        batch.multimesh=mm
        batch.position=Vector3(BOX_CENTRE.x,0.,BOX_CENTRE.y)
        batch.material_override=paint
        host.add_child(batch)
        batches.append(mm)
    advance(0.,nav)

func advance(t,nav):
    if batches.is_empty():return
    for i in PATRONS:
        var at=fposmod(t+(i+.37)*period/PATRONS,period)
        var leg=legs.back()
        for l in legs:
            if at<l.start+l.travel+l.hold:
                leg=l
                break
        var elapsed=at-leg.start
        var dist=minf(leg.length,elapsed*1.15)
        var line: Curve2D=leg.curve
        var p=line.sample_baked(dist)
        var direction=line.sample_baked(minf(leg.length,dist+.12))-line.sample_baked(maxf(0.,dist-.12))
        var yaw=atan2(direction.x,direction.y)
        var walk=1.
        if leg.hold>0.:
            walk=1.-smoothstep(leg.travel-.12,leg.travel+.26,elapsed)
            yaw=lerp_angle(yaw,leg.facing,1.-walk)
        var local=Vector3(p.x-BOX_CENTRE.x,nav.floor_height(p)+.025,p.y-BOX_CENTRE.y)
        var mm=batches[i%2]
        mm.set_instance_transform(i/2,Transform3D(Basis(Vector3.UP,yaw),local))
        mm.set_instance_custom_data(i/2,Color(fposmod(dist/1.35,1.)*.25,(17.+12.*fposmod(t/8.8+i*.618,1.))/64.,walk,1.))
