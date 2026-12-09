extends RefCounted

# A gallery or a district promenade already has a surveyed walking line. Keep
# each resident's distance along it and let nearby people affect the next stride.
const Space=preload("res://records/pedestrian_space.gd")
const Steering=preload("res://records/pedestrian_steering.gd")
var floors={}
var channels={}

func floor_space(level):
    if not floors.has(level): floors[level]=Space.new()
    return floors[level]

func reset():
    floors.clear()
    channels.clear()

func put(person,level,p,visible):
    var floor=floor_space(level)
    if visible: floor.set_foot(person,p)
    else: floor.remove(person)

func sample(dt):
    if dt<=0.: return
    for floor in floors.values(): floor.sample_motion(dt)

func follow(person,level,curve,current,goal,sign_dir,pace,dt,looped,nav,traffic=null,machines=null):
    var span=curve.get_baked_length()
    var floor=floor_space(level)
    var at=floor.positions.get(person,curve.sample_baked(current))
    var gap=fposmod(goal-current,span) if looped else absf(goal-current)
    if gap<.002 or dt<=0.: return [current,at,0.]
    var aim=current+sign_dir*minf(.48,gap)
    var centre=curve.sample_baked(fposmod(aim,span) if looped else aim)
    var front=curve.sample_baked(current).direction_to(centre)
    if front.length_squared()<.1: return [current,at,0.]
    var neighbours=floor.neighbours(person,at,Steering.RANGE,true)
    if not channels.has(person): channels[person]={}
    var w=channels[person]
    w.at=at
    var steer=Steering.intent(w,front,pace,neighbours,dt)
    var stride=minf(gap,pace*steer.y*dt)
    var s=current+sign_dir*stride
    if looped: s=fposmod(s,span)
    var path_point=curve.sample_baked(s)
    var side=w.get("offset",0.)
    var next_side=move_toward(side,clampf(steer.x*1.55,-.80,.80),.82*dt)
    # Ease back onto the surveyed stopping point for work or boarding.
    next_side*=minf(1.,gap/.65)
    for offset in [next_side,side,0.]:
        var next=at.move_toward(path_point+front.orthogonal()*-offset,pace*dt)
        if not nav.levels.walk.clear(next,level) or Space.hits(at,next,neighbours): continue
        if level==0:
            if not nav.levels.walk.fixtures.open_span(at,next): continue
            if traffic and not traffic.entering(at,next): continue
            if machines:
                var bot=machines.nearest(next)
                if bot!=null and next.distance_squared_to(bot)<at.distance_squared_to(bot): continue
        var distance=at.distance_to(next)
        w.offset=(next-path_point).dot(front.rotated(PI*.5))
        floor.set_foot(person,next)
        return [s,next,distance]
    return [current,at,0.]
