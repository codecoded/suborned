extends Node3D

const Balance=preload("res://records/patrol_balance.gd")
const Rounds=preload("res://records/robot_rounds.gd")
const Drive=preload("res://records/robot_drive.gd")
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
    patrol.rig=Balance.new(patrol.body,kit.paint,kit.amber_display)
    index_robots()

func start(duty,kind,points,pace,dwell,people):
    var shell=Node3D.new()
    shell.name=duty
    add_child(shell)
    var stops=points.map(func(p):return people.nav.restore_point(p))
    var at=stops[0]
    var radius=kit.RADII.get(kind,.67)
    var raw=people.nav.avoid(at,stops[1],[],radius)
    var lane=Drive.lane(at,raw,people.nav,radius,[])
    var direction=at.direction_to(lane[1]) if lane.size()>1 else Vector2.DOWN
    var yaw=atan2(direction.x,direction.y)
    var drive=Drive.DRIVE[kind]
    var axle=at+direction*drive.x
    var bot={"body":shell,"bottom":float(contacts.PRINTS.data[kind].bottom),"lods":[],"rig":null,"at":at,
        "axle":axle,"previous_axle":axle,"yaw":yaw,"previous_yaw":yaw,"drive":drive,"speed":0.,"turn":0.,
        "travel":0.,"stops":stops,"index":1,"wait":0.,"blocked":0.,"pace":pace,"dwell":dwell,
        "stroke":0.,"previous_stroke":0.,"radius":radius,"tier":-1}
    Drive.set_lane(bot,lane)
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
    for w in people.walkers:
        if not people.lives.households.has(w.person.id): mark_foot(w.at)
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
    bot.previous_axle=bot.axle
    bot.previous_yaw=bot.yaw
    bot.previous_stroke=bot.stroke
    var previous_travel=bot.travel
    if bot.wait>0.:
        bot.wait=maxf(0.,bot.wait-STEP)
        var phase=1.-bot.wait/bot.dwell
        bot.stroke=smoothstep(0.,.37,phase)*(1.-smoothstep(.63,1.,phase))
    elif not bot.path.is_empty():
        Drive.step(bot,STEP,people,neighbours(bot))
    elif not (bot==patrol and siding and bot.at.distance_to(bot.stops[2])<.20):
        if bot.at.distance_to(bot.stops[bot.index])<.20:
            bot.index=(bot.index+1)%(2 if bot==patrol else bot.stops.size())
            bot.wait=bot.dwell
            bot.turn=0.
        Drive.route(bot,people.nav.avoid(bot.at,bot.stops[bot.index],[],bot.radius),people.nav)
    if bot.rig:bot.rig.roll(bot.travel-previous_travel,bot.yaw-bot.previous_yaw,STEP)

func advance(dt,people,camera,service):
    if siding!=service:
        siding=service
        patrol.index=2 if service else 0
        Drive.route(patrol,people.nav.route(patrol.at,patrol.stops[patrol.index]),people.nav)
        patrol.wait=0.
    accumulator+=minf(dt,.25)
    while accumulator>=STEP:
        index_feet(people)
        for bot in bots:tick(bot,people)
        index_robots()
        accumulator-=STEP
    for bot in bots:kit.pose(bot,accumulator/STEP,people,camera)
    contacts.draw_near(camera)
