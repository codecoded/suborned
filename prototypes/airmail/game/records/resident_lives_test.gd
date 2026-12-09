extends RefCounted

func run(t):
    var g=t.g
    var p=g.people
    var life=p.lives
    var original=JSON.parse_string(JSON.stringify(g.snapshot()))
    var travel=preload("res://records/pedestrian_travel_test.gd").new()
    travel.run(t)
    var active={}
    for role in p.L.CAST: active[p.DATA.data.cast[role].id]=true
    for w in p.walkers: active[w.person.id]=true
    for resident in life.decks: active[resident.id]=true
    for role in life.VELVET: active[life.VELVET[role]]=true
    var remote=0
    for d in p.district_crowds.districts:
        for a in d.people: active[a.person.id]=true; remote+=1
    var theatre=p.district_crowds.matinee
    for patron in theatre.patrons: active[patron.id]=true
    active[theatre.attendant.id]=true
    t.expect(life.roster.size()==life.DATA.data.people.size() and active.size()==life.VELVET.size()+p.L.CAST.size()+p.GROUND_COUNT+p.DECK_COUNT+remote+theatre.PATRONS+1,"One graph identity for every civic, gallery, district and cinema resident")
    t.expect(life.roster.values().all(func(n):return n.home!="" and n.stops.size()>0 and life.due(n,1442)==life.due(n,2)),"Every resident has a home and a day that continues over midnight")
    var graph_ties=life.DATA.data.ties
    for id in life.mates:
        var partner=life.mates[id].id
        t.expect(graph_ties.any(func(edge):return not edge[4] and ((edge[0]==id and edge[1]==partner) or (edge[1]==id and edge[0]==partner))),"Two people sharing a break have a published relationship")
    var peak_door=0
    var square_counts=[]
    var ticket_visits={}
    var outside_walkers={}
    var square=Rect2(-77,-20,35,23)
    var actual_sites={}
    var lawful=true
    for step in 1650:
        g.advance(.1)
        if step%10==0: travel.sample_square(p,floori(step*.1))
        if step%30==0:
            peak_door=maxi(peak_door,p.walkers.filter(func(a):return a.at.distance_to(p.L.ANCHORS.waitress)<1.8).size())
            var in_square=0
            for w in p.walkers:
                if life.households.has(w.person.id): continue
                if not w.has("speaks_to"):
                    lawful=lawful and life.places.pavements.on_surface(w.at)
                if square.has_point(w.at): in_square+=1
                elif w.covered>.03: outside_walkers[w.person.id]=true
                if w.get("arrived",false) and w.intent[2]=="Meridian Tickets":
                    ticket_visits[w.person.id]=true
            square_counts.append(in_square)
    square_counts.sort()
    t.expect(travel.longest_hold<=7,"A person with an errand keeps moving through the fountain square (longest hold %ds, %s)" % [travel.longest_hold,travel.held_resident])
    t.expect(square_counts.max()<=21 and square_counts[square_counts.size()>>1]<=16 and outside_walkers.size()>=32,
        "The café and ticket square share the opening foot traffic with the rest of the district")
    t.expect(not ticket_visits.is_empty() and life.places.slots["Meridian Tickets"].size()==3,
        "A resident actually stops at Meridian, with space for the two booking windows and rail map")
    var plots=p.nav.HARBOUR.data.paving.plots.map(func(plot):return p.nav.rect(plot))
    var on_pavement=true
    for points in life.places.slots.values():
        for foot in points:
            if not plots.any(func(plot):return plot.has_point(foot)): on_pavement=false
    t.expect(on_pavement and lawful,"Residents travel on public paving or a marked crossing and choose a stopping place on the pavement")
    var nearest_pairs=0
    for id in life.history:
        for event in life.history[id]:
            if event[2]=="arrived": actual_sites[event[4]]=true
            elif event[2]=="met": nearest_pairs+=1
    t.expect(peak_door<=6 and actual_sites.size()>=7,"Regular journeys reach distinct places while leaving Inez's doorway free")
    t.expect(nearest_pairs>0,"At least one pair rendezvous in person during the opening quarter hour")
    var witness=p.walkers.filter(func(a):return not a.has("speaks_to") and not life.households.has(a.person.id) and a.has("life_goal"))[0]
    var aim=witness.life_goal
    p.scatter(witness.at,.12,.45)
    for step in 6: g.advance(.05)
    var interrupted=JSON.parse_string(JSON.stringify(g.snapshot()))
    var witness_at=witness.at
    var serial=life.serial
    g.apply_snapshot(interrupted)
    t.expect(witness.has("flee_until") and witness.at.distance_to(witness_at)<.01 and life.serial==serial,"Loading a disrupted journey restores its traveller without inventing a visit")
    for step in 170: g.advance(.08)
    var log=life.history.get(witness.person.id,[])
    t.expect(not witness.has("flee_until") and log.any(func(e):return e[2]=="interrupted") and log.any(func(e):return e[2]=="resumed"),"The witness history keeps both interruption and return")
    t.expect(life.places.slots.values().all(func(s):return s.size()>0) and p.nav.clear(aim),"Every bound street destination has walkable stopping places")
    print("HARBOUR RESIDENT LIVES · graph ",life.roster.size()," · people in scene ",active.size()," · peak at café door ",peak_door," · visited sites ",actual_sites.size()," · meetings ",nearest_pairs)
    saved_ticket_square(t,original)
    market_passage(t, original)
    g.apply_snapshot(original)

func saved_ticket_square(t,original):
    const GUEST="p-z-harbour-sunset-coffee-02"
    var p=t.g.people
    var old=original.residents.duplicate(true)
    old.erase("street_rounds")
    old.erase("visit_arrivals")
    var at=Vector2(-61.,-7.863)
    var duty=["work",p.lives.roster[GUEST].work,"Café pavement tables",""]
    old.positions[GUEST]=[at.x,at.y,-66.,-15.,duty,1,false,0.,-1.58,-500,false]
    p.lives.restore(p,old,12.)
    var w=p.walkers[p.lives.slots[GUEST]]
    t.expect(w.at.distance_to(at)<.005,"An old café crowd loads at its last visible positions")
    p.step_walker(w,p.lives.slots[GUEST],12.)
    var goal=w.life_goal
    var leg=w.round
    t.expect(w.at.distance_to(at)<.15 and w.intent[2]!="Café pavement tables" and w.path.size()>0,
        "The Sunset Coffee worker leaves the square on foot for the current shift")
    p.lives.restore(p,p.lives.save(p),12.)
    t.expect(w.life_goal==goal and w.round==leg,"Saving during an errand preserves the chosen stop and leg on reload")

func market_passage(t, original):
    const Entry = preload("res://records/rocket_entry.gd")
    const COOK = "p-cafe-08"
    const STALLHOLDER = "p-z-harbour-lantern-market-07"
    const NEIGHBOUR = "p-cafe-07"
    var g=t.g
    var people=g.people
    var lives=people.lives
    var legacy=original.residents.duplicate(true)
    var rows=legacy.positions
    var old_home=["home","home-rocket-west","Rocket Market terrace",""]
    var start=Vector2(-65.848,27.257)
    var counter=Vector2(-66.401,27.49)
    rows[COOK]=[start.x,start.y,-66.768,24.521,old_home,1,false,0.,-1.69,-500,false]
    rows[NEIGHBOUR]=[-67.24,25.78,-67.24,25.78,old_home,1,true,25.,2.3,-500,true]
    var job=["work",lives.roster[STALLHOLDER].work,"Rocket Market terrace",""]
    rows[STALLHOLDER]=[counter.x,counter.y,counter.x,counter.y,job,1,true,45.,0.,-500,false]
    var clock=people.update_clock
    var requests=people.pavement.requests.duplicate(true)
    lives.restore(people,legacy,50.1)
    var cook=people.walkers[lives.slots[COOK]]
    var neighbour=people.walkers[lives.slots[NEIGHBOUR]]
    var vendor=people.walkers[lives.slots[STALLHOLDER]]
    t.expect(cook.at.distance_to(start)<.01 and cook.life_goal==Entry.DOORSTEP and not lives.households.has(COOK),"A returning resident loads on his feet, with a route to the flats")
    t.expect(neighbour.at==Entry.DOORSTEP and lives.households.has(NEIGHBOUR),"Someone already at home stays indoors when loading the old market")
    t.expect(g.world.has_node(NodePath(Entry.SITE)) and people.nav.clear(Entry.DOORSTEP) and Entry.WALLS.all(func(wall):return not people.nav.clear(wall.get_center())),"The residents' doorway shares its walls with the street navigation")
    var minimum=INF
    for step in 75:
        advance_pair(people,vendor,cook)
        minimum=minf(minimum,cook.at.distance_to(vendor.at))
    t.expect(cook.at.distance_to(start)>2. and minimum>=people.pavement.SPACE-.002,"A standing stallholder lets the cook through the narrow market corner without overlap")
    for step in 850:
        if lives.households.has(COOK): break
        advance_pair(people,vendor,cook)
    var arrivals=lives.history.get(COOK,[]).filter(func(event):return event[2]=="arrived" and event[4]==Entry.SITE)
    t.expect(lives.households.has(COOK) and cook.at.distance_to(Entry.DOORSTEP)<.12 and not arrivals.is_empty(),"The cook goes indoors and records his arrival only at the rear door")
    people.update_clock=clock
    people.pavement.requests=requests

func advance_pair(people,vendor,cook):
    people.update_clock+=people.STEP
    for walker in [vendor,cook]:
        people.step_walker(walker,people.lives.slots[walker.person.id],people.update_clock)
