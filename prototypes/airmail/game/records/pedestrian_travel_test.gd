extends RefCounted

const Space=preload("res://records/pedestrian_space.gd")
const Steering=preload("res://records/pedestrian_steering.gd")
const Streets=preload("res://records/resident_streets.gd")
const MIDDLE=Vector2(-50,-9)
const FOUNTAIN_APPROACH=Rect2(-77,-25,34,27.7)

var resting_feet={}
var longest_hold=0
var held_resident=""

# Sample every visible civilian, including those with an empty route. A count
# of successful footfalls cannot detect someone who never took a step.
func sample_square(people,second):
    for w in people.walkers:
        var id=w.person.id
        var at_stop=w.get("arrived",false) and w.has("life_goal") and w.at.distance_squared_to(w.life_goal)<.36
        if w.has("speaks_to") or people.lives.households.has(id) or at_stop or not FOUNTAIN_APPROACH.has_point(w.at):
            resting_feet.erase(id)
            continue
        var prior=resting_feet.get(id)
        if prior==null or w.at.distance_squared_to(prior[0])>.28*.28:
            resting_feet[id]=[w.at,second]
        elif second-prior[1]>longest_hold:
            longest_hold=second-prior[1]
            held_resident=w.person.name

class LaneTest:
    var pavement=Space.new()
    var machine=null
    var traffic=null
    var lives
    var walkers=[]
    var update_clock=0.

func encounter(game,positions,goals,paces,stationary=false):
    var block=LaneTest.new()
    block.lives=game.people.lives
    for i in positions.size():
        var at=MIDDLE+positions[i]
        var w={"at":at,"path":PackedVector2Array([MIDDLE+goals[i]]),"blocked":0.,"covered":0.,
            "arrived":false,"intent":["work","","",""]}
        block.walkers.append(w)
        block.pavement.set_foot(i,at)
    var closest=INF
    var first_yield=0.
    var planted=0
    for tick in 92:
        block.pavement.sample_motion(Steering.STEP)
        var gap=block.walkers[0].at.distance_to(block.walkers[1].at)
        for i in block.walkers.size():
            var w=block.walkers[i]
            if w.path.is_empty() or (stationary and i==1): continue
            w.covered=0.
            w.path=Steering.walk(block,w,i,w.path,paces[i],true)
            if i==0 and tick>4 and w.covered<.005: planted+=1
            if first_yield==0. and (absf(w.get("pass_turn",0.))>.22 or w.get("pass_pace",1.)<.8): first_yield=gap
        block.update_clock+=Steering.STEP
        closest=minf(closest,block.walkers[0].at.distance_to(block.walkers[1].at))
    return [closest,first_yield,planted,block.walkers[0].at-MIDDLE,block.walkers[1].at-MIDDLE]

func run(t):
    var head=encounter(t.g,[Vector2(-4,0),Vector2(4,0)],[Vector2(5,0),Vector2(-5,0)],[1.45,1.45])
    t.expect(head[1]>2. and head[0]>.72 and head[2]==0 and head[3].x>3.5 and head[4].x< -3.5,
        "Opposing walkers anticipate each other and pass without a planted stop")
    var crossing=encounter(t.g,[Vector2(-3.2,0),Vector2(0,-3.2)],[Vector2(3,0),Vector2(0,2.)],[1.22,1.28])
    t.expect(crossing[1]>1.4 and crossing[0]>=Space.SPACE-.001 and crossing[3].x>1. and crossing[4].y>1.4,
        "Perpendicular foot traffic gives way before the two paths meet")
    var queue=encounter(t.g,[Vector2(-4,0),Vector2(-1.7,0)],[Vector2(4,0),Vector2(4,0)],[1.55,.66])
    t.expect(queue[0]>=Space.SPACE and queue[3].x>0. and queue[4].x>1.8,"A faster walker adjusts to a slower one ahead")
    var stopped=encounter(t.g,[Vector2(-3.5,0),Vector2.ZERO],[Vector2(4,0),Vector2.ZERO],[1.35,0.],true)
    t.expect(stopped[0]>=Space.SPACE and stopped[3].x>2.8,"A waiting pedestrian can be passed on the pavement")
    var lanes=t.g.people.lives.places.pavements
    var a=Vector2(-41,-10.)
    var b=Vector2(-13,-10.)
    var route=lanes.route(a,b)
    var valid=not route.is_empty() and route[-1]==b
    var crossed=false
    for target in route:
        var n=maxi(1,ceili(a.distance_to(target)/.10))
        for j in range(1,n+1):
            var at=a.lerp(target,float(j)/n)
            valid=valid and lanes.on_surface(at)
            if at.x> -33. and at.x< -20.: crossed=true
        a=target
    t.expect(valid and crossed and not lanes.clear(Vector2(-26.5,-16.)), "The public route crosses Orbit Walk between the painted edges")
    var cook=Streets.stops("work","Fountain Court",{"job":"cook"})
    var server=Streets.stops("work","Fountain Court",{"job":"server"})
    t.expect("Rocket Market terrace" in cook and "Café pavement tables" in server and cook!=server,"The kitchen and dining room have different errands on the same shift")
    var places=t.g.people.lives.places
    var fountain=t.g.L.FOUNTAIN
    var viewpoints=places.slots["Fountain Court"]
    t.expect(viewpoints.size()>=3 and Array(viewpoints).all(func(p):return absf(p.distance_to(fountain)-4.12)<.05),
        "Fountain visitors can stop beside the basin outside the main approach")
    var approach=places.approach_path(MIDDLE,"Rocket Market terrace",17)
    t.expect(not approach.is_empty() and approach[-1].distance_to(MIDDLE)>15. and places.pavements.clear(approach[-1]),
        "A full market has a real approach on its own pavement")
    print("HARBOUR WALKING · head-on turn ",snappedf(head[1],.01)," m · passing gap ",snappedf(head[0],.01)," m · crossing gap ",snappedf(crossing[0],.01)," m")
