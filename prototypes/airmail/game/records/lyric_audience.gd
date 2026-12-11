extends RefCounted
# A small circulating matinee audience. Two local wardrobe batches share the city's baked poses.
const Alarm = preload("res://records/crowd_alarm.gd")
const BOX_CENTRE = Vector2(36.,-31.)
const PATRONS = 16
const WARDROBES = [2,4,5,6]
# Street, west steps, programme, counter, entrance, south steps and the walk back.
# Each held stop includes its duration and the direction the patron faces.
const STOPS = [
    [Vector2(29.1,-41.7),2.,PI*.45], [Vector2(29.2,-37.8),1.8,PI*.5],
    [Vector2(32.1,-37.6),3.2,PI*.43], [Vector2(33.1,-36.6),4.2,PI*.5],
    [Vector2(31.1,-35.4),.6,PI], [Vector2(29.3,-34.1),1.7,PI*.28],
    [Vector2(28.5,-27.65),0.,0.], [Vector2(32.55,-27.65),1.6,PI],
    [Vector2(42.53,-28.70),2.2,PI], [Vector2(46.18,-28.72),3.2,PI],
    [Vector2(45.,-21.3),0.,0.], [Vector2(29.,-24.1),0.,0.],
    [Vector2(28.7,-33.6),0.,0.], [Vector2(28.9,-40.0),1.6,-PI*.45]
]
var legs = []
var patrons=[]
var attendant
var lives
var booked={}
var batches = []
var period = 0.
var ground_feet=PackedVector2Array()

func build(host,paint,outfits,nav):
    lives=host.lives
    for i in PATRONS: patrons.append(lives.claim("circus-","Lyric Cinema"))
    attendant=lives.claim("lantern-papers-","Lyric box office")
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
    for i in WARDROBES.size():
        var mm = MultiMesh.new()
        mm.transform_format=MultiMesh.TRANSFORM_3D
        mm.use_custom_data=true
        mm.mesh=outfits[WARDROBES[i]].mesh
        mm.instance_count=PATRONS/WARDROBES.size() + (1 if i==0 else 0)
        mm.custom_aabb=AABB(Vector3(-9.,-.1,-12.),Vector3(21.,3.2,24.))
        var batch=MultiMeshInstance3D.new()
        batch.multimesh=mm
        batch.position=Vector3(BOX_CENTRE.x,0.,BOX_CENTRE.y)
        batch.material_override=paint
        host.add_child(batch)
        batches.append(mm)
    # A member of staff at the wicket shares its wardrobe batch and idle pose.
    var clerk=Vector3(34.77-BOX_CENTRE.x,.04,-36.48-BOX_CENTRE.y)
    batches[0].set_instance_transform(PATRONS/WARDROBES.size(),Transform3D(Basis(Vector3.UP,-PI*.5),clerk))
    batches[0].set_instance_custom_data(PATRONS/WARDROBES.size(),Color(.11,.43,0.,1.))
    advance(0.,nav)

func advance(t,nav):
    if batches.is_empty():return
    ground_feet.clear()
    lives.remote_at[attendant.id]=Vector3(34.77,0,-36.48)
    var working=lives.present_at(attendant,true)
    var wicket=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(34.77-BOX_CENTRE.x,.04,-36.48-BOX_CENTRE.y))
    batches[0].set_instance_transform(PATRONS/WARDROBES.size(),wicket if working else Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
    if working: lives.local_stop(attendant,"Lyric box office")
    for i in PATRONS:
        var patron=patrons[i]
        var pace=.94+posmod(patron.id.hash(),12)*.01
        var at=fposmod(t*pace+(i+.37)*period/PATRONS,period)
        var leg=legs.back()
        for l in legs:
            if at<l.start+l.travel+l.hold:
                leg=l
                break
        var elapsed=at-leg.start
        var dist=minf(leg.length,elapsed*1.15)
        var line: Curve2D=leg.curve
        var p=line.sample_baked(dist)
        lives.remote_at[patron.id]=Vector3(p.x,0,p.y)
        var direction=line.sample_baked(minf(leg.length,dist+.12))-line.sample_baked(maxf(0.,dist-.12))
        var yaw=atan2(direction.x,direction.y)
        var walk=1.
        if leg.hold>0.:
            walk=1.-smoothstep(leg.travel-.12,leg.travel+.26,elapsed)
            yaw=lerp_angle(yaw,leg.facing,1.-walk)
            if elapsed>=leg.travel and leg==legs[3]: lives.present_at(patron,true)
            if elapsed>=leg.travel and not lives.away.has(patron.id) and booked.get(i,-1.)!=leg.start:
                booked[i]=leg.start
                lives.local_stop(patron,"Lyric Cinema")
        var local=Vector3(p.x-BOX_CENTRE.x,nav.floor_height(p)+.025,p.y-BOX_CENTRE.y)
        var mm=batches[i%WARDROBES.size()]
        if lives.away.has(patron.id):
            mm.set_instance_transform(i/WARDROBES.size(),Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
            continue
        ground_feet.append(p)
        var seed=patron.id.hash()
        var bscale=Vector3(.96+posmod(seed>>4,9)*.01,.95+posmod(seed>>8,11)*.01,.96+posmod(seed>>4,9)*.01)
        mm.set_instance_transform(i/WARDROBES.size(),Transform3D(Basis(Vector3.UP,yaw).scaled(bscale),local))
        mm.set_instance_custom_data(i/WARDROBES.size(),Color(fposmod(dist/Alarm.walk_stride(WARDROBES[i%WARDROBES.size()]),1.)*.25,(17.+12.*fposmod(t/8.8+i*.618,1.))/64.,walk,(posmod(seed,15)+.5)/16.))
