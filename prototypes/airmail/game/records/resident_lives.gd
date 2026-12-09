extends RefCounted

const DATA=preload("res://records/resident_lives.json")
const Places=preload("res://records/resident_places.gd")
const Streets=preload("res://records/resident_streets.gd")
const START_MINUTE=17*60+24
const STREET_GROUPS=["quay-","cafe-","meridian-court-","records-office-","pier-","market-","orbit-","sunset-coffee-"]
var places=Places.new()
var roster={}
var claimed={}
var slots={}
var mates={}
var relationships={}
var special={}
var history={}
var serial=0
var run=""
var minute=START_MINUTE
var last_cast=-1
var decks=[]
var galleries=preload("res://records/gallery_residents.gd").new()
var households={}
var away={}
var visit_arrivals={}
var deferred_visits={}
var agenda_cache={}
# The public names on a street order remain role names until the cell identifies the crew.
# Medina, Boulanger and Harper already share workmate edges in the Records graph.
const VELVET={"quay_captain":"p-records-office-34","bay_lookout":"p-records-office-61","quay_lookout":"p-records-office-73",
    "quay_wing":"p-z-harbour-ferry-landing-10","wheelman":"p-z-harbour-ferry-landing-02"}

func setup(nav,casting):
    places.setup(nav)
    run=Crypto.new().generate_random_bytes(14).hex_encode()
    for p in DATA.data.people: roster[p.id]=p
    for role in VELVET: claimed[VELVET[role]]=role
    for role in casting.cast:
        var id=casting.cast[role].id
        claimed[id]=role
        special[role]=id
    for role in ["driver","waitress"]: claimed[casting.scout_reads[role].partner]=role+" colleague"
    for tie in DATA.data.ties:
        if tie[4]: continue
        if not relationships.has(tie[0]): relationships[tie[0]]=[]
        relationships[tie[0]].append([tie[1],tie[2]])
        if tie[3]:
            if not relationships.has(tie[1]): relationships[tie[1]]=[]
            relationships[tie[1]].append([tie[0],tie[2]])

func claim(group,purpose):
    for p in DATA.data.people:
        if not claimed.has(p.id) and (group.is_empty() or group in p.id):
            claimed[p.id]=purpose
            return p
    if group!="": return claim("",purpose)
    return {}

func street_person(i,partners):
    if partners.has(i): return roster[partners[i].id]
    return claim(STREET_GROUPS[i%STREET_GROUPS.size()],"street")

func bind(walkers):
    for i in walkers.size(): slots[walkers[i].person.id]=i
    for w in walkers:
        var id=w.person.id
        if w.has("speaks_to") or mates.has(id): continue
        for edge in relationships.get(id,[]):
            var other=edge[0]
            if not slots.has(other) or mates.has(other) or walkers[slots[other]].has("speaks_to"): continue
            if edge[1] not in ["workmate","family","regular"]: continue
            var start=posmod((id+other).hash(),23)
            var host=roster[other]
            var address=host.home if edge[1]=="family" or host.work=="" else host.work
            var site=Places.site_for(address,"visit")
            mates[id]={"id":other,"site":site,"address":address,"offset":start,"relation":edge[1]}
            mates[other]={"id":id,"site":site,"address":address,"offset":start,"relation":edge[1]}
            break

static func due(p,absolute):
    var now=posmod(absolute,1440)
    var next=p.stops[0]
    for stop in p.stops:
        if stop[0]>now: break
        next=stop
        if now<stop[1]: return [stop[2],stop[3],stop[0]]
    # Short gaps in the source are specifically travel between two timed activities.
    for stop in p.stops:
        if stop[0]>now: return ["commute",stop[3],next[1]]
    return ["home",p.home,next[1]]

func scheduled(p):
    if not agenda_cache.has(p.id): agenda_cache[p.id]=due(p,minute)
    return agenda_cache[p.id]

func present_at(p,exit):
    if exit:
        if scheduled(p)[0]=="home": away[p.id]=true
        else: away.erase(p.id)
    return not away.has(p.id)

func intent(w):
    var id=w.person.id
    var day=scheduled(w.person)
    var buddy=mates.get(id)
    if buddy!=null and day[0] in ["work","meal","evening"]:
        var window=posmod(minute-(START_MINUTE+buddy.offset),120)
        var other=roster[buddy.id]
        var other_day=scheduled(other)
        if window<9 and minute>=deferred_visits.get(id,-1) and other_day[0] in ["work","meal","evening"] and visit_open(w,buddy,minute-window):
            return ["visit",buddy.address,buddy.site,buddy.id]
    return [day[0],day[1],Places.site_for(day[1],day[0]),""]

func visit_open(w,buddy,start):
    var met=w.get("met_at",-500)
    if met>=start: return minute-met<2
    for id in [w.person.id,buddy.id]:
        var waiting=visit_arrivals.get(id,-500)
        if waiting>=start and minute-waiting>=3: return false
    return true

func record(id,what,address,site,other=""):
    if not history.has(id): history[id]=[]
    var trail=history[id]
    if not trail.is_empty():
        var last=trail[-1]
        if last[2]==what and last[3]==address and last[4]==site and last[5]==other and last[1]==minute: return
    serial+=1
    trail.append([serial,minute,what,address,site,other])
    if trail.size()>32: trail.pop_front()

func same_duty(current,due_now):
    return current.size()==4 and current[0]==due_now[0] and current[1]==due_now[1] and current[3]==due_now[3]

func begin(people,w,opening=false):
    var id=w.person.id
    var dest=intent(w)
    w.erase("seeking_slot")
    var goal=null
    var preferred=null
    w.conversing=false
    if dest[3]!="" and slots.has(dest[3]):
        var friend=people.walkers[slots[dest[3]]]
        if friend.get("intent",[])==["visit",dest[1],dest[2],id] and friend.has("life_goal"):
            preferred=friend.life_goal
    var round_index=int(w.get("round",0))
    var stops_today=Streets.stops(dest[0],dest[2],w.person)
    for attempt in maxi(4,stops_today.size()):
        var leg=round_index+attempt
        dest[2]=stops_today[posmod(leg,stops_today.size())]
        goal=places.reserve(id,dest[2],id.hash()+leg*13,preferred)
        if goal==null: continue
        var start=w.at
        if opening:
            var prior=Streets.opening_origin(dest,stops_today,leg,Places.site_for(w.person.work,"work"))
            var origin=places.origin(prior,id.hash()+leg)
            if origin!=null: start=origin
        var path=places.route(start,goal)
        if path.is_empty() and start.distance_to(goal)>.45: continue
        w.intent=dest
        w.life_goal=goal
        w.path=path
        w.round=leg
        w.arrived=false
        w.stall=0.
        if opening: stage_opening(people,w,start)
        return
    if dest[0]=="visit":
        # Both colleagues carry on with their shift if the meeting frontage
        # is full. They can meet at their next appointment by the usual rules.
        var window=posmod(minute-(START_MINUTE+mates[id].offset),120)
        deferred_visits[id]=minute+9-window
        deferred_visits[dest[3]]=deferred_visits[id]
        people.walkers[slots[dest[3]]].erase("checked_minute")
        begin(people,w,opening)
        return
    places.release(id)
    if opening:
        var slot=slots[id]
        w.at=people.safe_spawn(w.at,people.pavement.neighbours(slot,w.at,3.).map(func(body):return body[0]))
        w.prev=w.at
        people.pavement.set_foot(slot,w.at)
    w.intent=dest
    w.seeking_slot=true
    w.path=places.approach_path(w.at,dest[2],id.hash())
    w.life_goal=w.at if w.path.is_empty() else w.path[-1]
    w.arrived=false
    w.wait=1.+.2*posmod(id.hash(),5) if w.path.is_empty() else 0.

func stage_opening(people,w,start):
    var id=w.person.id
    var slot=slots[id]
    var dest=w.intent
    var goal=w.life_goal
    var indoors=false
    if dest[0]=="home":
        var travel=0.
        var at=start
        for point in w.path:
            travel+=at.distance_to(point)/w.pace
            at=point
        indoors=posmod(minute-scheduled(w.person)[2],1440)*12.>=travel
    var on_post=dest[0] in ["work","meal","evening"] and posmod(id.hash(),5)==0
    if indoors or (on_post and people.pavement.neighbours(slot,goal,.85).is_empty() and people.can_spawn(goal,[])):
        w.at=goal
        w.path.clear()
        w.arrived=true
        record(id,"arrived",dest[1],dest[2])
        if indoors:
            households[id]=true
            places.release(id)
        else:
            places.face_frontage(w)
            w.wait=Streets.pause(w)*(.2+.7*posmod(id.hash(),19)/19.)
    else:
        var entry=places.opening(people,w,start,w.path,goal)
        w.at=entry[0]
        w.path=entry[1]
        if not w.path.is_empty():
            var heading=w.path[0]-w.at
            w.yaw=atan2(heading.x,heading.y)
    w.prev=w.at
    w.facing=w.yaw
    if indoors: people.pavement.remove(slot)
    else: people.pavement.set_foot(slot,w.at)

func tick(people,w):
    if w.get("seeking_slot",false) or not w.has("life_goal") or not same_duty(w.get("intent",[]),intent(w)):
        begin(people,w)
        return
    var id=w.person.id
    var reach=.12 if w.intent[2]==Places.RocketEntry.SITE else .52
    if w.at.distance_to(w.life_goal)>reach:
        w.path=places.route(w.at,w.life_goal)
        w.wait=.5
        return
    var d=w.intent
    if not w.get("arrived",false):
        record(id,"arrived",d[1],d[2])
        w.arrived=true
        w.erase("pass_id"); w.pass_turn=0.; w.pass_pace=1.
        places.face_frontage(w)
        if d[3]!="": visit_arrivals[id]=minute
        if d[0]=="home":
            households[id]=true
            people.pavement.remove(slots[id])
            places.release(id)
        w.wait=.5 if d[3]!="" else Streets.pause(w)
        return
    if d[3]!="":
        var friend=people.walkers[slots[d[3]]]
        w.conversing=false
        if not friend.has("flee_until") and friend.get("arrived",false) and friend.get("intent",[]).size()==4 and friend.intent[3]==id and w.at.distance_to(friend.at)<2.65 and people.nav.levels.walk.fixtures.open_span(w.at,friend.at):
            var delta=friend.at-w.at
            w.yaw=atan2(delta.x,delta.y)
            w.conversing=true
            if w.get("met_at",-500)<minute-10:
                record(id,"met",d[1],d[2],d[3])
                record(d[3],"met",d[1],d[2],id)
                w.met_at=minute
                friend.met_at=minute
        w.wait=1.4
    else:
        w.round+=1
        begin(people,w)

func home_step(people,w,i):
    if not households.has(w.person.id): return false
    if posmod(minute,1440)==w.get("home_checked",-1): return true
    w.home_checked=posmod(minute,1440)
    if intent(w)[0]=="home": return true
    if not people.pavement.neighbours(i,w.at,1.).is_empty() or not people.can_spawn(w.at,[]): return true
    households.erase(w.person.id)
    w.erase("life_goal")
    w.prev=w.at
    people.pavement.set_foot(i,w.at)
    return false

func alarm(w,action):
    if w.has("intent"): record(w.person.id,action,w.intent[1],w.intent[2])

func save(people):
    var walkers=people.walkers
    var alarms={}
    var duties={}
    var positions={}
    for w in walkers:
        if w.has("speaks_to"):
            duties[w.speaks_to]=[w.at.x,w.at.y,w.stop,w.wait,w.yaw]
        elif not w.has("life_goal"): continue
        if w.has("flee_until"):
            var source=w.alarm_source
            var refuge=w.get("escape_to",w.at)
            alarms[w.person.id]=[maxf(0.,w.flee_until-people.update_clock),[source.x,source.y],[refuge.x,refuge.y],w.get("flee_route",false),maxf(0.,w.get("alarm_at",0.)-people.update_clock)]
        if w.has("speaks_to"): continue
        positions[w.person.id]=[w.at.x,w.at.y,w.life_goal.x,w.life_goal.y,w.intent,w.round,w.get("arrived",false),w.wait,w.facing,w.get("met_at",-500),households.has(w.person.id),w.get("seeking_slot",false)]
    return {"graph":DATA.data.graph,"street_rounds":2,"visit_arrivals":visit_arrivals.duplicate(),"deferred_visits":deferred_visits.duplicate(),"run":run,"serial":serial,"history":history.duplicate(true),"positions":positions,"alarms":alarms,"duties":duties,"quarters":people.district_crowds.state(),"galleries":galleries.state(),"away":away.keys()}

func restore(people,data,clock):
    minute=START_MINUTE+floori(clock/12.)
    agenda_cache.clear()
    if data is not Dictionary or data.get("graph","")!=DATA.data.graph or typeof(data.get("run"))!=TYPE_STRING or data.run.length()!=28: return
    run=data.run
    last_cast=-1
    serial=maxi(0,int(data.get("serial",0)))
    history={}
    local_minutes.clear()
    away.clear()
    visit_arrivals.clear()
    deferred_visits.clear()
    for id in data.get("deferred_visits",{}):
        if mates.has(id):
            deferred_visits[id]=clampi(int(data.deferred_visits[id]),minute,minute+9)
    for id in data.get("visit_arrivals",{}):
        if mates.has(id): visit_arrivals[id]=int(data.visit_arrivals[id])
    for id in data.get("away",[]):
        if roster.has(id): away[id]=true
    galleries.restore(data.get("galleries",{}))
    people.pavement.last_feet.clear()
    people.pavement.velocities.clear()
    people.district_crowds.restore(data.get("quarters",{}),clock)
    for id in data.get("history",{}):
        if roster.has(id) and data.history[id] is Array: history[id]=data.history[id].slice(-32)
    var positions=data.get("positions",{})
    if positions is not Dictionary: return
    places.occupied.clear()
    households.clear()
    for id in positions:
        if slots.has(id) and not people.walkers[slots[id]].has("speaks_to"): people.pavement.remove(slots[id])
    for id in positions:
        if not slots.has(id): continue
        var row=positions[id]
        var w=people.walkers[slots[id]]
        if w.has("speaks_to") or row is not Array or row.size() not in [11,12] or row[4] is not Array or row[4].size()!=4: continue
        var d=row[4]
        if not places.slots.has(d[2]) or not DATA.data.places.has(d[1]) or (d[3]!="" and not slots.has(d[3])): continue
        var at=Vector2(row[0],row[1])
        var goal=Vector2(row[2],row[3])
        if not at.is_finite() or not goal.is_finite(): continue
        var rocket_home=d[0]=="home" and Places.RocketEntry.serves(d[1])
        var returning=rocket_home and (d[2]!=Places.RocketEntry.SITE or not goal.is_equal_approx(Places.RocketEntry.DOORSTEP))
        if returning:
            d=["home",d[1],Places.RocketEntry.SITE,""]
            goal=Places.RocketEntry.DOORSTEP
            if row[10]: at=goal
        if not people.nav.clear(at) and Places.RocketEntry.WALLS.any(func(wall):return wall.grow(.65).has_point(at)):
            at=people.nav.restore_point(at)
        if not people.nav.clear(at) or not people.nav.clear(goal): continue
        for key in ["flee_until","flee_route","escape_to","alarm_source","resume","run_blend","alarm_pose","alarm_at","home_checked","checked_minute"]: w.erase(key)
        w.at=at; w.prev=at; w.life_goal=goal; w.intent=d; w.round=int(row[5]); w.arrived=bool(row[6])
        w.seeking_slot=row.size()==12 and row[11] and not row[10]
        for key in ["pass_id","pass_turn","pass_pace","walk_speed","detour_until"]: w.erase(key)
        w.conversing=false
        w.erase("rebook")
        if d[0]=="work" and not row[10] and int(data.get("street_rounds",0))<2:
            var workplace=Places.site_for(d[1],"work")
            if not data.has("street_rounds") or d[2] not in Streets.stops("work",workplace,w.person): w.rebook=true
        if not row[10] and not places.pavements.clear(goal): w.rebook=true
        if not row[10] and not w.seeking_slot and d[2]=="Fountain Court" and not Array(places.slots[d[2]]).any(func(p):return p.distance_squared_to(goal)<.01):
            w.rebook=true
        w.wait=clampf(row[7],0.,60.); w.yaw=row[8]; w.facing=w.yaw; w.met_at=row[9]; w.covered=0.; w.stall=0.
        if returning and not row[10]: w.arrived=false; w.wait=0.
        w.path=PackedVector2Array() if w.arrived else places.route(at,goal)
        if row[10]: households[id]=true
        else:
            people.pavement.set_foot(slots[id],at)
            if not rocket_home and not w.seeking_slot: places.occupied[id]=goal
        restore_alarm(people,w,data.get("alarms",{}).get(id,[]))
    for role in data.get("duties",{}):
        if not people.speakers.SLOTS.has(role): continue
        var v=data.duties[role]
        if v is not Array or v.size()!=5: continue
        var p=Vector2(v[0],v[1])
        if not p.is_finite() or not people.nav.clear(p): continue
        var slot=people.speakers.SLOTS[role]
        var w=people.walkers[slot]
        for key in ["flee_until","flee_route","escape_to","alarm_source","alarm_at","resume","run_blend","alarm_pose"]: w.erase(key)
        w.at=p; w.prev=p; w.stop=clampi(int(v[2]),0,1); w.wait=clampf(v[3],0.,45.)
        w.covered=0.; w.blocked=0.; w.facing=v[4]; w.yaw=v[4]
        w.path=people.nav.route(p,w.circuit[w.stop])
        people.pavement.set_foot(slot,p)
        restore_alarm(people,w,data.get("alarms",{}).get(w.person.id,[]))

func restore_alarm(people,w,alarm):
    if alarm is Array and alarm.size()==5 and alarm[0]>0. and alarm[1] is Array and alarm[1].size()==2 and alarm[2] is Array and alarm[2].size()==2:
        w.flee_until=people.update_clock+clampf(alarm[0],0.,12.)
        w.alarm_source=Vector2(alarm[1][0],alarm[1][1])
        w.escape_to=Vector2(alarm[2][0],alarm[2][1])
        w.flee_route=alarm[3]
        w.alarm_at=people.update_clock+clampf(alarm[4],0.,3.)
        w.path=people.nav.route(w.at,w.escape_to)

var local_minutes={}
var remote_at={}
func local_stop(p,site):
    var last=local_minutes.get(p.id,[])
    if last.size()==2 and last[0]==minute and last[1][2]==site: return
    var d=scheduled(p)
    var key=[d[0],d[1],site]
    local_minutes[p.id]=[minute,key]
    if last.size()==2 and last[1]==key: return
    record(p.id,"arrived",d[1],site)

const ACTIVITY={"work":"On shift","home":"Heading home","meal":"On a meal break","visit":"Meeting a neighbour",
    "commute":"Commuting","evening":"Out for the evening","errand":"Running an errand","pre-shift":"Waiting for work"}

func screen_distance(game,eye,at,screen,best):
    if game.camera.is_position_behind(at) or eye.distance_squared_to(at)>225.: return INF
    var body=at+Vector3.UP*.9
    var centre=game.camera.unproject_position(body)
    var miss=centre.distance_to(screen)
    if miss>=best or miss>maxf(10.,centre.distance_to(game.camera.unproject_position(body+Vector3.UP*.72))): return INF
    if not game.fire.targets.sees_person(eye+Vector3.UP*1.5,at) or not game.fire.targets.clear_line(game.camera.global_position,body): return INF
    return miss

func observe(game,screen):
    var eye=game.people.nodes[str(game.active)].global_position
    var best=INF
    var person={}
    var activity=""
    for w in game.people.walkers:
        if households.has(w.person.id): continue
        var miss=screen_distance(game,eye,game.people.place(w.at),screen,best)
        if not is_finite(miss): continue
        best=miss
        person=w.person
        var d=w.get("intent",[])
        activity="On duty" if d.is_empty() else ACTIVITY.get(d[0],"Passing through")
        if not d.is_empty() and w.get("arrived",false):
            if w.get("conversing",false): activity="Talking with a neighbour"
            elif d[0]=="work": activity=Streets.workplace_activity(w)
            elif d[2]=="Café pavement tables": activity="At a pavement table"
            elif d[2]=="Fountain Court": activity="Watching the fountain"
            elif d[2]=="Meridian Tickets": activity="Reading the rail map" if w.life_goal.y < -5. else "At the booking window"
        if w.has("flee_until"): activity="Taking shelter"
    for id in remote_at:
        if away.has(id): continue
        var p=remote_at[id]
        var miss=screen_distance(game,eye,game.people.place(Vector2(p.x,p.z),int(p.y)),screen,best)
        if not is_finite(miss): continue
        best=miss
        person=roster[id]
        activity=ACTIVITY.get(scheduled(person)[0],"Passing through")
    if person.is_empty(): return false
    game.feedback("%s · %s. %s." % [person.name,str(person.job).replace("-"," "),activity])
    return true

func time(people,clock):
    minute=START_MINUTE+floori(clock/12.)
    if minute==last_cast: return
    last_cast=minute
    agenda_cache.clear()
    var posts={"waitress":["Café pavement tables","cafe-entrance"],"guard":["Records steps","office-entrance"],"clerk":["Dispatch door",""],"porter":["Dispatch door",""],"driver":["Records motor court",""],"councillor":["Records reading room",""]}
    for role in special:
        if not people.nodes.has(role): continue
        var w=roster[special[role]]
        var at=people.point(people.nodes[role])
        var site=posts[role][0]
        var address=posts[role][1] if posts[role][1]!="" else w.work
        if at.distance_to(people.L.ANCHORS[role])>4.:
            if at.distance_to(people.L.ANCHORS.waitress)<4.: site="Café pavement tables"; address="cafe-entrance"
            elif at.distance_to(people.L.ANCHORS.car)<5.: site="Fountain Court"; address=roster[special.driver].work
            else: continue
        if not DATA.data.places.has(address): continue
        var previous=history.get(w.id,[])
        if previous.is_empty() or previous[-1][4]!=site: record(w.id,"arrived",address,site)

func check_shift(people,w):
    if w.get("checked_minute",minute-1)==minute: return
    w.checked_minute=minute
    if w.erase("rebook") or (w.has("life_goal") and not same_duty(w.get("intent",[]),intent(w))):
        w.wait=0.
        begin(people,w)

func rival_visit(role,site,action="arrived"):
    var p=roster[VELVET[role]]
    var previous=history.get(p.id,[])
    if previous.is_empty() or previous[-1][2]!=action or previous[-1][4]!=site:
        record(p.id,action,"office-bay" if site=="Dispatch door" else "p-z-harbour-quay-01-post",site)
