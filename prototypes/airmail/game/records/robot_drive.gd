extends RefCounted

const Sites=preload("res://records/street_services.gd")
# Drive axle relative to the model origin, acceleration, service brake, max yaw rate.
const DRIVE={
    "Porter":Vector4(-.525, .75, 1.12, 1.62),
    "Runner":Vector4(-.035, 1.65, 2.1, 3.12),
    "Clerk":Vector4(.115, 1.05, 1.48, 2.05),
    "Patrol":Vector4(0., 1.45, 1.95, 2.3)
}

static func forward(yaw):
    return Vector2(sin(yaw),cos(yaw))

# Pull only across traversable pavement. Keep the same gutters, machine clearances
# and transient body reservations as the route the grid just returned.
static func open_span(a,b,nav,radius,obstacles):
    var segment=b-a
    var length_sq=segment.length_squared()
    if length_sq<.000001:return true
    for item in obstacles:
        var t=clampf((item[0]-a).dot(segment)/length_sq,0.,1.)
        if t>0. and (a+t*segment).distance_squared_to(item[0])<(radius+item[1]+.10)**2:return false
    var steps=ceili(sqrt(length_sq)/.23)
    for i in range(1,steps+1):
        var p=a+segment*(float(i)/steps)
        if not nav.clear(p) or nav.levels.walk.fixtures.obstructs(p,radius):return false
        if in_fixture(p,radius):return false
    return true

static func in_fixture(p,radius):
    for id in Sites.SITES:
        var site=Sites.SITES[id]
        if p.distance_squared_to(site[1])>9.:continue
        var box=Sites.area(site)
        if p.distance_squared_to(p.clamp(box.position,box.end))<radius*radius:return true
    return false

static func lane(at,path,nav,radius,obstacles):
    var points=PackedVector2Array([at])
    var i=0
    while i<path.size():
        var last=path.size()-1
        while last>i and not open_span(points[-1],path[last],nav,radius,obstacles):last-=1
        if points[-1].distance_squared_to(path[last])>.00001:points.append(path[last])
        i=last+1
    return points

static func route(bot,raw,nav,obstacles=[]):
    set_lane(bot,lane(bot.at,raw,nav,bot.radius,obstacles))

static func set_lane(bot,points):
    bot.erase("tight_lane")
    var axles=PackedVector2Array()
    # Working stops mark the centre of the machine. Offset each chassis waypoint
    # onto the driven axle so that a porter turns about its wheels, not its nose.
    for i in range(1,points.size()):
        var approach=points[i-1].direction_to(points[i])
        axles.append(points[i]+approach*bot.drive.x)
    bot.path=axles

static func clearance(at,heading,close,radius):
    var available=INF
    for item in close:
        var relative=item[0]-at
        var along=relative.dot(heading)
        if along<=0.:continue
        var side_sq=maxf(0.,relative.length_squared()-along*along)
        var limit_sq=(radius+item[1]+.10)**2
        if side_sq<limit_sq:available=minf(available,maxf(0.,along-sqrt(limit_sq-side_sq)))
    return available

static func moving_closer(a,b,close,radius):
    for item in close:
        var d=b.distance_squared_to(item[0])
        if d<(radius+item[1]+.10)**2 and d+.000001<a.distance_squared_to(item[0]):return true
    return false

# A rear axle can swing a long porter's nose out of a narrow bay. In that
# case follow the original pavement cells with the centre of the machine and
# solve the wheel motion backwards. For a centre step (side, along), axle
# offset z and yaw change 2q, zero lateral slip gives tan(q)=side/(along-2z).
static func enter_tight_lane(bot,people,close):
    var target=bot.stops[bot.index]
    var raw=people.nav.avoid(bot.at,target,close,bot.radius+.18)
    bot.speed=0.
    bot.turn=0.
    if raw.is_empty():return
    bot.tight_lane=raw

static func tight_step(bot,dt,people,close):
    var lane_points=bot.tight_lane
    while not lane_points.is_empty() and bot.at.distance_squared_to(lane_points[0])<.000001:lane_points.remove_at(0)
    if lane_points.is_empty():
        bot.path.clear()
        bot.erase("tight_lane")
        bot.speed=0.
        bot.turn=0.
        return
    var direction=bot.at.direction_to(lane_points[0])
    var gap=bot.at.distance_to(lane_points[0])
    var remaining=gap if lane_points.size()==1 else INF
    var free=clearance(bot.at,direction,close,bot.radius)
    var pace=minf(bot.pace,sqrt(2.*bot.drive.z*minf(free,remaining)))
    var speed=move_toward(bot.speed,pace,dt*(bot.drive.y if pace>bot.speed else bot.drive.z))
    var distance=minf(gap,minf(free,(bot.speed+speed)*.5*dt))
    var front=forward(bot.yaw)
    var right=Vector2(front.y,-front.x)
    var side=direction.dot(right)
    var along=direction.dot(front)
    var offset=bot.drive.x
    var angle=0.
    if absf(offset)>.001:
        angle=2.*wrapf(atan2(distance*side,distance*along-2.*offset),-PI*.5,PI*.5)
        var limit=bot.drive.w*dt
        if absf(angle)>limit:
            angle=signf(angle)*limit
            var q=angle*.5
            distance=clampf(-2.*offset*sin(q)/(side*cos(q)-along*sin(q)),0.,distance)
    else:
        angle=clampf(angle_difference(bot.yaw,atan2(direction.x,direction.y)),-bot.drive.w*dt,bot.drive.w*dt)
    var centre=bot.at+direction*distance
    if distance<.00001 or in_fixture(centre,bot.radius) or not people.nav.clear(centre) or people.nav.levels.walk.fixtures.obstructs(centre,bot.radius) or moving_closer(bot.at,centre,close,bot.radius):
        bot.speed=0.
        bot.blocked+=dt
        if bot.blocked>1.2:
            people.pavement.request_room(bot.body.name,bot.at,direction,people.update_clock)
            enter_tight_lane(bot,people,close)
            bot.blocked=0.
        return
    if people.traffic and not people.traffic.entering(bot.at,centre,bot.radius):
        bot.speed=0.
        return
    var yaw=bot.yaw+angle
    var axle=centre+forward(yaw)*offset
    bot.travel+=(axle-bot.axle).dot(forward(bot.yaw+angle*.5)) if absf(offset)>.001 else distance
    bot.at=centre
    bot.axle=axle
    bot.yaw=yaw
    bot.speed=minf(speed,distance/dt+bot.drive.y*dt*.5)
    bot.turn=angle/dt
    bot.blocked=0.

static func step(bot,dt,people,close):
    if bot.has("tight_lane"):
        tight_step(bot,dt,people,close)
        return
    # Crossing a waypoint consumes no simulation time. A one-tick hold here
    # would show up as a hitch at every intermediate corner on a 60 Hz display.
    while bot.path.size()>1 and bot.axle.distance_squared_to(bot.path[0])<.22*.22:
        bot.path.remove_at(0)
    var goal=bot.path[0]
    var gap=bot.axle.distance_to(goal)
    var final_stop=bot.path.size()==1
    if final_stop and gap<.012:
        bot.path.clear()
        bot.speed=0.
        bot.turn=0.
        return
    var to_goal=bot.axle.direction_to(goal)
    var error=angle_difference(bot.yaw,atan2(to_goal.x,to_goal.y))
    var rate=clampf(error*5.,-bot.drive.w,bot.drive.w)
    var turn=move_toward(bot.turn,rate,dt*bot.drive.w*4.)
    var angle=turn*dt
    if signf(angle)==signf(error):angle=signf(angle)*minf(absf(angle),absf(error))
    var heading=forward(bot.yaw+angle*.5)
    var free=clearance(bot.at,heading,close,bot.radius)
    var stop_distance=gap if final_stop else INF
    if not final_stop:
        var bend=to_goal.angle_to(goal.direction_to(bot.path[1]))
        if absf(bend)>.80:stop_distance=gap
    var pace=bot.pace*(1.-smoothstep(.12,1.08,absf(error)))
    var braking=bot.drive.z
    pace=minf(pace,sqrt(2.*braking*minf(stop_distance,free)))
    var red=people.traffic and not people.traffic.entering(bot.at,bot.at+heading*(.12+bot.speed*bot.speed/(2.*braking)),bot.radius)
    if red:pace=0.
    var speed=move_toward(bot.speed,pace,dt*(bot.drive.y if pace>bot.speed else braking))
    var distance=minf(gap,minf(free,(speed+bot.speed)*.5*dt))
    var axle=bot.axle+heading*distance
    var centre=axle-forward(bot.yaw+angle)*bot.drive.x
    if not people.nav.clear(centre) or people.nav.levels.walk.fixtures.obstructs(centre,bot.radius):
        enter_tight_lane(bot,people,close)
        return
    var held=moving_closer(bot.at,centre,close,bot.radius) or in_fixture(centre,bot.radius)
    if held or (people.traffic and not people.traffic.entering(bot.at,centre,bot.radius)):
        bot.speed=0.
        bot.turn=0.
    else:
        bot.at=centre
        bot.axle=axle
        bot.yaw+=angle
        bot.turn=angle/dt
        bot.speed=speed
        bot.travel+=distance
    if held or (free<.07 and pace<.45):
        bot.blocked+=dt
        if bot.blocked>1.2:
            people.pavement.request_room(bot.body.name,bot.at,to_goal,people.update_clock)
            if bot.drive==DRIVE.Porter:
                # Swinging the porter's long nose can pin it beside a pedestrian.
                # Follow the clearance for its centre, as in a narrow loading bay.
                enter_tight_lane(bot,people,close)
            else:
                var detour=people.nav.avoid(bot.at,bot.stops[bot.index],close,bot.radius+.18)
                if not detour.is_empty():route(bot,detour,people.nav,close)
            bot.blocked=0.
    else:bot.blocked=0.
