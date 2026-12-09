extends RefCounted

func run(t):
    var g=t.g
    var p=g.people
    var life=p.lives
    var original=JSON.parse_string(JSON.stringify(g.snapshot()))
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
    var actual_sites={}
    for step in 1650:
        g.advance(.1)
        if step%30==0:
            peak_door=maxi(peak_door,p.walkers.filter(func(a):return a.at.distance_to(p.L.ANCHORS.waitress)<1.8).size())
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
    g.apply_snapshot(original)
