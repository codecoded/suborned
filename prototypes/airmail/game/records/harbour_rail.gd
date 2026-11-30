extends RefCounted

const PLAN = preload("res://records/harbour_plan.json")
const STOCK = preload("res://records/harbour_train.scn")
var services = {}
var trains = []
var tickets = {}
var last_time = 0.

func setup(world):
    var kit=STOCK.instantiate()
    for line in PLAN.data.rail:
        services[line.id]=line
        for stop in line.stops:
            var p=stop.at
            world.letter(world,stop.name.to_upper()+"   ·   "+line.name.to_upper(),Vector3(p.x,line.height+2.3,p.z),.20,"#ffe9b8")
    for t in PLAN.data.trains:
        var line=services[t[0]]
        var cars=[]
        var livery=StandardMaterial3D.new()
        livery.albedo_color=Color({"civic":"e39478","sphere":"74b9af","sunset":"e9b260"}[line.id])
        livery.metallic=.28
        livery.roughness=.32
        for i in 3:
            var car=Node3D.new()
            world.add_child(car)
            for name in ["car","stripe","door","door","joint" if i==1 else "nose"]:
                var n=kit.get_node(name).duplicate()
                if name=="stripe": n.material_override=livery
                if name=="nose" and i==2: n.rotation.y=PI
                car.add_child(n,true)
            cars.append(car)
        trains.append({"line":line,"offset":t[1],"cars":cars,"stop":-1,"distance":0.})
    kit.free()
    advance(0.)

func pose(line,d):
    var f=fposmod(d,line.length) if line.closed else clampf(d,0.,line.length)
    f=f/line.length*(line.shape.size()-1)
    var i=mini(floori(f),line.shape.size()-2)
    var a=line.shape[i]
    var b=line.shape[i+1]
    var k=f-i
    return Vector3(lerpf(a[0],b[0],k),lerp_angle(a[2],b[2],k),lerpf(a[1],b[1],k))

func advance(t):
    last_time=t
    for train in trains:
        var line=train.line
        var f=fposmod(t+train.offset,line.period)/line.period*line.schedule.size()
        var a=line.schedule[floori(f)]
        var b=line.schedule[(floori(f)+1)%line.schedule.size()]
        var delta=b[0]-a[0]
        if line.closed and delta < -line.length*.5: delta+=line.length
        train.distance=a[0]+delta*fmod(f,1.)
        train.stop=int(a[1])
        var opened=lerpf(a[2],b[2],fmod(f,1.))
        for i in 3:
            var p=pose(line,train.distance+(1-i)*PLAN.data.carriagePitch)
            var car=train.cars[i]
            car.position=Vector3(p.x,line.height,p.z)
            car.rotation.y=p.y
            for j in 2: car.get_child(2+j).position=Vector3(-1.54,0.,(2*j-1)*(.4+opened*.81))

func offers(game):
    var id=str(game.active)
    if tickets.has(id): return []
    var pos=game.location(id)
    var region=game.nav.levels.walk.region_at(pos).get("id","")
    var results=[]
    for line in services.values():
        var from=-1
        var shortest=INF
        for i in line.stops.size():
            var stop=line.stops[i]
            var at=Vector2(stop.at.x,stop.at.z)
            if stop.area==region and pos.distance_to(at)<shortest:
                shortest=pos.distance_to(at)
                from=i
        if from<0: continue
        for i in line.stops.size():
            if i!=from: results.append({"line":line.id,"from":from,"to":i,"label":line.stops[i].name+" · "+line.name})
    return results

func book(g,offer):
    var station=services[offer.line].stops[offer.from]
    var dest=Vector2(station.at.x,station.at.z)
    var ids=[]
    for i in 4:
        var id=str(i)
        if not g.all_selected and i!=g.active: continue
        if tickets.has(id) or g.nav.levels.walk.region_at(g.location(id)).get("id")!=station.area: return false
        ids.append(id)
    var ready=[]
    for id in ids:
        if not g.people.walk(id,dest,int(station.at.level)):
            for other in ready: g.people.walk(other,g.location(other),int(g.people.layers[other]))
            return false
        ready.append(id)
    for id in ids:
        tickets[id]={"line":offer.line,"from":offer.from,"to":offer.to,"on":-1,"party":ids.duplicate()}
    g.follow=true
    g.feedback("Walk to "+station.name+" and board for "+services[offer.line].stops[offer.to].name+".")
    return true

func update_passengers(g):
    for id in tickets.keys():
        if not tickets.has(id): continue
        var ticket=tickets[id]
        var line=services[ticket.line]
        var station=line.stops[ticket.from]
        if ticket.on<0:
            var ready=true
            for other in ticket.party:
                if not tickets.has(other): continue
                if g.people.trips.has(other) or g.people.layers[other]!=station.at.level or g.location(other).distance_to(Vector2(station.at.x,station.at.z))>1.8:
                    ready=false
                    break
            if not ready: continue
            for i in trains.size():
                if trains[i].line.id==line.id and trains[i].stop==ticket.from:
                    for other in ticket.party:
                        if tickets.has(other): tickets[other].on=i
                    break
        if ticket.on<0: continue
        var train=trains[ticket.on]
        if train.stop==ticket.to:
            var exit=line.stops[ticket.to].at
            var p=Vector2(exit.x,exit.z)+Vector2(int(id)%2,int(id)/2)
            p=g.nav.levels.walk.nearest(p,int(exit.level))
            g.people.layers[id]=int(exit.level)
            g.people.nodes[id].position=g.people.place(p,int(exit.level))
            g.people.nodes[id].show()
            tickets.erase(id)
            if id==str(g.active): g.feedback(line.stops[ticket.to].name+" station")
        else:
            g.people.nodes[id].position=train.cars[1].position+Vector3.UP*.35
            g.people.nodes[id].hide()

func save():
    return tickets.duplicate(true)

func restore(g,saved):
    for id in tickets:
        if g.people.nodes.has(id): g.people.nodes[id].show()
    tickets.clear()
    for id in saved:
        var s=saved[id]
        if not g.people.nodes.has(id) or not services.has(s.line): continue
        if int(s.on)>=trains.size() or int(s.from)<0 or int(s.to)<0 or maxi(int(s.to),int(s.from))>=services[s.line].stops.size(): continue
        tickets[id]=s.duplicate(true)
        tickets[id].on=int(s.on)
