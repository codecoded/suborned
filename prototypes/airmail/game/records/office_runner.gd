extends Node3D

const Rounds=preload("res://records/robot_rounds.gd")
const STEP=1./15.
const CELL=4.
var kit=preload("res://records/service_robot.gd").new()
var bots=[]
var contacts
var patrol
var siding=false
var robot_zones={}
var feet={}
var accumulator=0.

func setup(world,people,_story):
    contacts=world.streets.machines.contacts
    kit.setup(world)
    for run in Rounds.RUNS:
        var bot=start(run[0],run[1],run[4],run[2],run[3],people)
        kit.dress(bot,run[1])
    var points=people.nav.PLAN.data.patrol.map(func(p):return people.nav.point(p))
    patrol=start("Records patrol","Patrol",points,1.45,1.35,people)
    world.heritage.place(patrol.body,"Patrol104",Vector3.ZERO)
    index_robots()

func start(duty,kind,points,pace,dwell,people):
    var shell=Node3D.new()
    shell.name=duty
    add_child(shell)
    var stops=points.map(func(p):return people.nav.restore_point(p))
    var at=stops[0]
    var path=people.nav.route(at,stops[1])
    var direction=(path[0]-at) if not path.is_empty() else Vector2.DOWN
    var bot={"body":shell,"bottom":float(contacts.PRINTS.data[kind].bottom),"lods":[],"wheels":[],"flag":null,"head":null,"at":at,"prev":at,
        "stops":stops,"index":1,"path":path,"wait":0.,"blocked":0.,"spin":0.,"last_spin":0.,
        "yaw":atan2(direction.x,direction.y),"pace":pace,"dwell":dwell,"radius":.67,"tier":-1}
    shell.position=kit.seated(bot,at,people)
    contacts.track(kind,shell,true)
    shell.rotation.y=bot.yaw
    bots.append(bot)
    return bot

func key(p):return Vector2i((p/CELL).floor())

func index_robots():
    robot_zones.clear()
    for bot in bots:
        var margin=Vector2.ONE*(bot.radius+.47)
        var low=key(bot.at-margin)
        var high=key(bot.at+margin)
        for x in range(low.x,high.x+1):
            for y in range(low.y,high.y+1):
                var k=Vector2i(x,y)
                if not robot_zones.has(k):robot_zones[k]=[]
                robot_zones[k].append(bot)

func nearest(p):
    var closest=null
    var best=INF
    for bot in robot_zones.get(key(p),[]):
        var dist=p.distance_squared_to(bot.at)
        if dist<(bot.radius+.37)**2 and dist<best:
            closest=bot.at
            best=dist
    return closest

func mark_foot(p):
    var k=key(p)
    if not feet.has(k):feet[k]=[]
    feet[k].append(p)

func index_feet(people):
    feet.clear()
    for id in people.nodes:
        if people.on_ground(id) and people.nodes[id].visible:mark_foot(people.point(people.nodes[id]))
    for w in people.walkers:mark_foot(w.at)
    for p in people.district_crowds.ground_feet:mark_foot(p)

func neighbours(bot):
    var points=[]
    var home=key(bot.at)
    for x in range(-1,2):
        for y in range(-1,2):
            for p in feet.get(home+Vector2i(x,y),[]):
                if bot.at.distance_squared_to(p)<12.25:points.append([p,.37])
    for other in bots:
        if other!=bot and bot.at.distance_squared_to(other.at)<12.25:points.append([other.at,other.radius])
    return points

func tick(bot,people):
    bot.prev=bot.at
    bot.last_spin=bot.spin
    if bot.wait>0.:
        bot.wait=maxf(0.,bot.wait-STEP)
        return
    if bot.path.is_empty():
        if bot==patrol and siding and bot.at.distance_to(bot.stops[2])<.2:return
        if bot.at.distance_to(bot.stops[bot.index])<.2:
            bot.index=(bot.index+1)%(2 if bot==patrol else bot.stops.size())
            bot.wait=bot.dwell
        bot.path=people.nav.route(bot.at,bot.stops[bot.index])
        return
    var close=neighbours(bot)
    var remaining=STEP*bot.pace
    while remaining>.00001 and not bot.path.is_empty():
        var aim=bot.path[0]
        var next=bot.at.move_toward(aim,remaining)
        if people.traffic and not people.traffic.entering(bot.at,next):break
        var blocked=false
        for item in close:
            var d=next.distance_squared_to(item[0])
            if d<(bot.radius+item[1]+.10)**2 and d<bot.at.distance_squared_to(item[0]):
                blocked=true
                break
        if blocked:
            bot.blocked+=STEP
            if bot.blocked>1.2:
                var detour=people.nav.avoid(bot.at,bot.stops[bot.index],close,bot.radius+.18)
                if not detour.is_empty():bot.path=detour
                bot.blocked=0.
            break
        var dist=bot.at.distance_to(next)
        if dist>.001:bot.yaw=atan2(next.x-bot.at.x,next.y-bot.at.y)
        bot.spin+=dist*8.7
        remaining-=dist
        bot.at=next
        bot.blocked=0.
        if next.distance_squared_to(aim)<.00001:bot.path.remove_at(0)
        else:break # Partial step spent this tick, including sub-ULP distances in the outer city.

func advance(dt,people,camera,service):
    if siding!=service:
        siding=service
        patrol.index=2 if service else 0
        patrol.path=people.nav.route(patrol.at,patrol.stops[patrol.index])
        patrol.wait=0.
    accumulator+=minf(dt,.25)
    while accumulator>=STEP:
        index_feet(people)
        for bot in bots:tick(bot,people)
        index_robots()
        accumulator-=STEP
    for bot in bots:kit.pose(bot,accumulator/STEP,dt,people,camera)
    contacts.draw_near(camera)
