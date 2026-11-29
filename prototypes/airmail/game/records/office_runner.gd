extends Node3D

const RUNNER = [preload("res://records/capsule_1.glb"),preload("res://records/capsule_2.glb")]
const PORTER = [preload("res://records/porter_1.glb"),preload("res://records/porter_2.glb")]
const CLERK = [preload("res://records/clerk_1.glb"),preload("res://records/clerk_2.glb")]
var bots = []
var patrol
var siding = false

func setup(world,people,_story):
    var nav = people.nav
    add_robot(RUNNER,[Vector2(-64,-26.3),Vector2(-42,-26.3)],people)
    add_robot(PORTER,[Vector2(2.7,-29.),Vector2(9.8,-29.0)],people)
    add_robot(CLERK,[Vector2(-71.4,-12.8),Vector2(-64.,-18.25)],people)
    var shell = Node3D.new()
    add_child(shell)
    world.heritage.place(shell,"Patrol104",Vector3.ZERO)
    var points = nav.PLAN.data.patrol.map(func(p): return nav.point(p))
    patrol = start(shell,points,people,1.45)

func add_robot(models,points,people):
    var shell = Node3D.new()
    add_child(shell)
    var bot = start(shell,points,people,.99)
    for scene in models:
        var body = scene.instantiate()
        shell.add_child(body)
        bot.lods.append(body)
        for child in body.find_children("*","Node3D",true,false):
            if "Wheel" in String(child.name): bot.wheels.append(child)
        var flag = body.find_child("Runner_Flag",true,false)
        if flag: bot.flags.append(flag)
    bot.lods[1].hide()

func start(shell,points,people,pace):
    var stops = points.map(func(p): return people.nav.restore_point(p))
    var at = stops[0]
    var bot = {"body":shell,"lods":[],"wheels":[],"flags":[],"at":at,"stops":stops,"index":1,
        "path":people.nav.route(at,stops[1]),"wait":0.,"blocked":0.,"spin":0.,"pace":pace}
    shell.position = people.place(at)
    bots.append(bot)
    return bot

func nearest(p):
    for bot in bots:
        if p.distance_squared_to(bot.at)<.58: return bot.at
    return null

func advance(dt,people,camera,service):
    if siding != service:
        siding = service
        patrol.index = 2 if service else 0
        patrol.path = people.nav.route(patrol.at,patrol.stops[patrol.index])
    for bot in bots:
        if bot.wait > 0.:
            bot.wait -= dt
        elif bot.path.is_empty():
            if bot != patrol or not siding:
                bot.index = (bot.index+1)%(2 if bot == patrol else bot.stops.size())
                bot.path = people.nav.route(bot.at,bot.stops[bot.index])
                bot.wait = 1.35
        else:
            var dest = bot.path[0]
            var next = bot.at.move_toward(dest,dt*bot.pace)
            var busy = people.nodes.values().any(func(n): return people.point(n).distance_squared_to(next)<.84)
            if not busy:
                for w in people.walkers:
                    if next.distance_squared_to(w.at)<.84:
                        busy = true
                        break
            if busy:
                bot.blocked += dt
                if bot.blocked>1.7 and (bot != patrol or not siding):
                    bot.index = 1-(bot.index%2)
                    bot.path = people.nav.route(bot.at,bot.stops[bot.index])
                    bot.blocked = 0.
            else:
                var direction = next-bot.at
                if direction.length_squared()>.00001:
                    bot.body.rotation.y = lerp_angle(bot.body.rotation.y,atan2(direction.x,direction.y),1.-exp(-dt*7.))
                bot.spin += bot.at.distance_to(next)*8.7
                bot.at = next
                bot.body.position = people.place(next)
                bot.blocked = 0.
                if next.distance_squared_to(dest)<.0001: bot.path.remove_at(0)
        if not bot.lods.is_empty():
            var near = camera.position.distance_squared_to(bot.body.position)<30.*30.
            bot.lods[0].visible = near
            bot.lods[1].visible = not near
            for wheel in bot.wheels: wheel.rotation.x = bot.spin
            for flag in bot.flags: flag.rotation.x = -.94 if bot.wait>.2 else 0.
