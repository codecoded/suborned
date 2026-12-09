extends RefCounted

func run(t):
    var g=t.g
    t.reset()
    var m=g.mission
    var s=m.velvet
    var crew=g.fire.crew
    var saved=g.snapshot()
    crew.quay_start()
    t.expect(m.phase=="escort" and m.carbon_filed and m.escort==1 and g.location("councillor").distance_to(g.L.ANCHORS.car)<9.,"Quick play stages the existing signed-fare story at the quay")
    var opening=g.snapshot()
    g.orbit.survey_bias=18.
    g.camera_height=4.
    t.expect(g.apply_snapshot(opening) and is_zero_approx(g.orbit.survey_bias) and is_equal_approx(g.camera_height,.05),"Reload keeps the quay framed below its gallery")
    g.apply_snapshot(saved)
    var lookout=g.people.nodes.quay_lookout
    var facing=Vector3(sin(lookout.rotation.y),0.,cos(lookout.rotation.y))
    t.expect(not crew.witness("quay_lookout",lookout.position-facing*1.5),"The lookout cannot recognise someone behind him")
    for i in 120: g.advance(.1)
    t.expect(crew.reached("quay_lookout",crew.TICKET_CORNER,1.),"The lookout walks the ticket frontage to check the pickup")
    for i in 120: g.advance(.1)
    t.expect(crew.reached("quay_lookout",s.POSTS.quay_lookout,1.) and s.phase=="watching","The lookout returns on foot and remains available to the Scout")
    g.apply_snapshot(saved)
    g.advance(.2)
    for i in 6: m.advance(m.SHIFT)
    crew.advance(.4)
    t.expect(s.phase=="watching" and not g.fire.available("quay_captain"),"A shift change alone never mobilises the Velvet Set")
    g.select(0,false)
    g.ui.orders.open_target("quay_lookout",Vector2(300,300))
    t.expect(g.ui.orders.actions.has(["watch","Watch"]),"Lookout offers a readable Scout order in the street")
    g.ui.orders.choose("watch")
    t.until(func(): return s.identified,"Scout could not read the lookout’s signal")
    g.select(1,false)
    t.expect(t.talk("quay_lookout","buy_lookout") and m.balance==2 and not g.fire.available("quay_lookout"),"The Fixer pays once and the lookout stops reporting")
    t.expect(not m.act("quay_lookout","buy_lookout",1),"The lookout cannot sell his silence twice")
    t.expect(t.talk("clerk","divert_sedan"),"The clerk can pass a false booking to the porter")
    t.until(func(): return s.ending=="diverted","The porter did not deliver the changed booking")
    t.expect(crew.reached("porter",crew.PHONE) and g.fire.trail==0 and not s.deployed,"A physical relay diverts the sedan without exposing the cell")
    var diverted=g.snapshot()
    t.expect(g.apply_snapshot(diverted) and s.ending=="diverted" and s.bought_off and m.balance==2,"Social outcome and payment survive reload")
    g.apply_snapshot(saved)
    m.act("driver","direct",1)
    t.until(func(): return s.deployed,"The signed pickup did not bring the car")
    t.expect(s.reason=="fare" and g.fire.available("quay_captain") and g.people.nodes.quay_wing.visible,"Wheelman arrives and his two passengers step into the street")
    t.expect(not g.world.traffic.space.pedestrian_step(Vector2(crew.sedan.position.x,crew.sedan.position.z),Vector2(crew.sedan.position.x,crew.sedan.position.z)),"The stopped saloon has a pedestrian footprint")
    m.phase="escort"
    var shots_before=g.fire.shots
    g.people.nodes.councillor.position=g.people.place(g.L.ANCHORS.car)
    crew.advance(.4)
    t.expect(s.challenged and not m.act("car","leave",1) and g.fire.shots==shots_before,"A drawn-up crew calls for the receipt before firing")
    var at_quay=g.snapshot()
    t.expect(m.choices("quay_captain",1).any(func(c): return c[0]=="sign_receipt"),"The captain offers the terms in person")
    g.apply_snapshot(at_quay)
    t.expect(s.blocked() and s.challenged and g.fire.available("quay_captain"),"The game restores a real, occupied blockade")
    var trail=g.fire.trail
    g.people.nodes["1"].position=g.people.place(g.L.ANCHORS.car)
    g.speaker="car"
    g.choose("car","sign_receipt")
    t.expect(s.ending=="receipt" and g.fire.trail==trail+1 and m.act("car","leave",1),"Signed release costs one Trail and opens extraction")
    g.apply_snapshot(at_quay)
    m.front_method="help"
    # Bring Arthur into view of the saloon. Issue the same refusal as the street menu.
    g.people.nodes.guard.position=g.people.place(Vector2(-50.,-.2))
    t.expect(m.act("car","call_bluff",1),"Refusal starts the stand-off")
    var guard_shots=g.fire.discharges.get("guard",0)
    t.until(func(): return g.fire.discharges.get("guard",0)>guard_shots,"Inez’s guard never intervened")
    t.expect(s.called_guard and g.fire.trail==trail,"Independent gunfire alerts the district without charging the cell Trail")
    for id in ["quay_captain","quay_wing","quay_lookout"]:
        g.fire.health[id]=0
        g.fire.fallen(id)
    t.until(func(): return s.ending=="broken","The outnumbered crew did not withdraw")
    t.expect(not s.blocked() and s.standing==0,"The public gives the cell no credit for Arthur’s fight")
    g.apply_snapshot(at_quay)
    var street={"0":Vector2(-53.,1.8),"1":Vector2(-54.3,1.1),"2":Vector2(-54.,-.3),"3":Vector2(-52.7,.25),
        "quay_captain":Vector2(-50.6,.9),"quay_wing":Vector2(-48.5,.9)}
    for id in street:
        crew.stop(id)
        g.people.nodes[id].position=g.people.place(street[id])
    # The live quay crowd can witness the same order the street command wheel issues.
    g.select(-1,false)
    t.expect(g.fire.issue("quay_captain"),"The whole cell has a clear fire order on the captain")
    t.until(func(): return not g.fire.alive("quay_captain"),"The cell could not stop the captain")
    t.expect(g.fire.issue("quay_wing"),"A second squad order reaches the escort")
    t.until(func(): return s.ending=="broken","The wheelman did not recall the crew after losing the captain and escort")
    t.expect(s.cell_fired and s.heard and s.standing==1 and g.fire.trail>trail and not s.blocked(),"A witnessed squad victory opens the quay and leaves a gunfire trail")
    var victory=g.snapshot()
    g.apply_snapshot(victory)
    t.expect(s.standing==1 and not g.fire.available("bay_lookout") and not m.act("car","sign_receipt",1),"A saved victory cannot reward, target or charge twice")
    t.expect(m.act("car","leave",1) and m.returned==0 and m.act("clerk","correct",1),"Word from the quay earns a courtesy correction from dispatch")
    g.apply_snapshot(saved)
    preload("res://records/combat/quay_reaction_test.gd").new().run(t)
    print("OFFICE VELVET SET ",t.errors)
