extends RefCounted

# Pocket door at the public Dispatch threshold. The touch plate travels with the leaf.
const AT = Vector2(-13.60,-29.50)
var leaf: Node3D
var travel = 0.
var delay = 0.
var linger = 0.
var operator_id = ""

func build(world):
    leaf = world.group("Dispatch pocket door")
    leaf.position=Vector3(AT.x,.09,AT.y)
    var kit=preload("res://court_builder.gd").new(leaf,world.finishes)
    kit.box(Vector3(0,1.02,0),Vector3(.055,2.04,1.48),"dark")
    kit.box(Vector3(0,1.38,0),Vector3(.064,.93,1.31),"glass")
    kit.box(Vector3(0,.69,0),Vector3(.067,.37,1.31),"teal")
    for face in [-1.,1.]:
        kit.box(Vector3(face*.040,.99,.04),Vector3(.023,.24,.16),"brass")
    kit.finish()

func pass_step(people,id,at,next,game):
    if not leaf or absf(next.y-AT.y)>.88 or absf(next.x-AT.x)>.55: return true
    if (next.x-at.x)*(AT.x-at.x)<=0.: return true
    linger=1.
    if travel>=.985:
        return true
    if operator_id=="":
        operator_id=id
        delay=.32
        var direction=Vector2(AT.x-at.x,AT.y+.04-at.y)
        people.nodes[id].rotation.y=atan2(direction.x,direction.y)
        if id.is_valid_int() and people.motion.available(id,game):
            people.motion.one_shot(people,id,"open_door",.73)
    return false

func advance(dt,people):
    if not leaf or (operator_id=="" and travel==0.): return
    delay=maxf(0.,delay-dt)
    if delay>0.: return
    if travel>=.985:
        for actor in people.nodes:
            if people.layers.get(actor,0)!=0: continue
            var at=people.point(people.nodes[actor])
            if absf(at.x-AT.x)<.82 and absf(at.y-AT.y)<.94:
                linger=1.
                break
    linger=maxf(0.,linger-dt)
    travel=move_toward(travel,1. if linger>0. else 0.,dt*2.8)
    leaf.position.z=AT.y+1.58*smoothstep(0.,1.,travel)
    if travel==0.: operator_id=""

func reset():
    travel=0.
    delay=0.
    linger=0.
    operator_id=""
    if leaf: leaf.position.z=AT.y
