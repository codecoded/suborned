extends RefCounted

func run(t):
    t.reset()
    var g = t.g
    var order = g.ui.orders
    var field = g.observations
    var people = g.people
    var m = g.mission
    people.update_cast_feet()
    for role in people.speakers.SLOTS:
        var post = people.speakers.POSTS[role][0]
        people.speakers.restore_listener_partner(people,role,{"at":[post.x,post.y],"wait":40.,"stop":1})
    people.nodes["2"].position = people.place(Vector2(-72.6,-14.6))
    people.nodes["1"].position = people.place(Vector2(12.9,-12.))
    people.nodes["3"].position = people.place(g.location("guard")+Vector2(.6,0.))
    g.select(2,false)
    order.open_target("waitress",Vector2(620,320))
    t.expect(["listen","Listen"] in order.actions,"A Tech standing by both voices can order Listen from the street")
    order.choose("listen")
    g.select(1,false)
    order.commit("driver","listen")
    g.select(3,false)
    var watcher = people.nodes["3"]
    var guard = people.nodes["guard"]
    var guard_at = guard.position
    watcher.rotation.y = -.9
    order.commit("guard","watch")
    t.expect(is_equal_approx(watcher.rotation.y, -.9), "Watch keeps the standing pose as the glance begins")
    # Let the subject cross the line of sight between two observation checks.
    guard.position = watcher.position + Vector3(0., 0., .8)
    field.advance(.04)
    var rightward = watcher.rotation.y
    guard.position = watcher.position + Vector3(-.8, 0., -.8)
    field.advance(.04)
    t.expect(rightward > -.9 and rightward < 0. and watcher.rotation.y < rightward,
        "The watcher eases toward a moving subject and can reverse the turn")
    guard.position = guard_at
    g.ui.hud.update_faces()
    t.expect(field.jobs.size()==3 and g.ui.buttons[2].status_line()=="Listening" and g.ui.buttons[3].status_line()=="Watching","Three independent orders show on their own portraits")
    t.expect(not g.ui.survey.subtitle.visible,"Selecting a watcher hides unrelated conversations")
    g.ui.toggle_journal()
    for i in 9: g.advance(.2)
    var snapshot = JSON.parse_string(JSON.stringify(g.snapshot()))
    g.ui.toggle_journal()
    var slot = people.speakers.SLOTS.waitress
    var shelter = people.speakers.POSTS.waitress[2]
    people.walkers[slot].at = shelter
    people.pavement.set_foot(slot,shelter)
    t.expect(people.listening_partner("waitress")==null,"A café conversation needs Milena physically present")
    g.apply_snapshot(snapshot)
    t.expect(field.jobs.size()==3 and people.listening_partner("waitress")!=null,"Loading brings back the three orders and Milena at her physical post")
    var watched = float(m.DATA.data.watch_seconds) - float(snapshot.observations["3"].left)
    t.expect(is_equal_approx(people.animations["3"].current_animation_position, watched),
        "Loading in mid-glance brings back the held pose")
    g.select(0,false)
    for i in 10: g.advance(.2)
    t.expect(m.scout_evidence.get("guard",{}).has("watch") and not m.scout_evidence.has("waitress"),"The guard Watch finishes while both conversations are still going")
    g.ui.journal.read_file("guard")
    t.expect(g.ui.journal.person=="guard" and g.ui.journal.file_name("guard")=="Public door guard" and m.met.is_empty(),"A filed guard has a readable role portrait before an introduction")
    for i in 160: g.advance(.2)
    t.expect(m.scout_evidence.get("waitress",{}).has("listen") and m.scout_evidence.get("driver",{}).has("listen"),"Two physical listeners can finish different conversations while the player reads a file")
    t.expect(m.history.any(func(s): return s.begins_with("Fixer · ")) and m.history.any(func(s): return s.begins_with("Tech · ")),"The journal credits the operative who actually heard each conversation")
    t.expect(m.unread.has("driver") and m.unread.has("waitress") and m.known.is_empty() and m.met.is_empty(),"Distant discoveries are unread portraits and preserve the cell's anonymity")
    g.ui.journal.hide()
    t.reset()
    people.nodes["2"].position = people.place(Vector2(-72.6,-14.6))
    g.select(2,false)
    order.commit("waitress","listen")
    g.select(1,false)
    t.expect(field.jobs.has(2),"Selecting the Fixer leaves the Tech at their post")
    g.select(2,false)
    t.expect(g.move_to(Vector2(-66.,-12.)) and not field.jobs.has(2),"A new move for the listener releases only that operative")
    t.reset()
    optics(t)
    t.reset()

func optics(t):
    var g = t.g
    var streets = g.world.streets
    var sight = g.fire.targets
    var feet = g.people.place(g.L.ANCHORS.public)
    var lens = streets.lenses.cabinet[0]
    t.expect(streets.watching(g,"cabinet",feet),"The entrance camera can see the public landing")
    var middle = lens.lerp(feet+Vector3.UP*1.6,.5)
    sight.occluders.append(AABB(middle-Vector3(.1,.045,.1),Vector3(.2,.09,.2)))
    t.expect(streets.watching(g,"cabinet",feet),"A hidden head still leaves a visible chest")
    sight.occluders.pop_back()
    sight.occluders.append(AABB(middle-Vector3(.5,.6,.5),Vector3(1.,1.2,1.)))
    t.expect(not streets.watching(g,"cabinet",feet),"A wall hides both paths from the real lens")
    sight.occluders.pop_back()
    var deck = Vector3(-60.,g.nav.levels.HEIGHT[1],-24.)
    t.expect(not sight.sees_person(deck+Vector3.UP*1.6,Vector3(-60.,0.,-24.)) and not sight.sees_person(Vector3(-60.,1.6,-24.),deck),"The Exchange balcony floor blocks observation in both directions")
    var scout = g.people.nodes["0"]
    scout.position = g.people.place(Vector2(-68.,-22.4),1)
    t.expect(g.nav.levels.contains(g.location("0"),1) and g.observations.can_observe(0,"waitress","watch"),"From the walkable Exchange rail the Scout can see Inez through the open side of the dining court")
    t.expect(not g.observations.can_observe(0,"waitress","listen"),"The same gallery is out of earshot of the café")
    t.expect(streets.visible_camera_at(g,0)==streets.CAMERA_NAMES.square_panel,"The square mast can see the Scout at the exposed rail")
    t.expect(g.mission.recorded_at.is_empty(),"Waiting on a gallery in camera view opens no incident")
    scout.position = g.people.place(Vector2(-68.,-24.),1)
    t.expect(not g.observations.can_observe(0,"waitress","watch"),"Moving back on the same landing breaks the view of the café")
    scout.position = g.people.place(Vector2(29.,-7.5),1)
    t.expect(g.nav.levels.contains(g.location("0"),1) and g.observations.can_observe(0,"guard","watch") and g.observations.can_observe(0,"driver","watch"),"The east walkway offers separate sightlines to Arthur and the driver")
    t.expect(streets.coverage.square_panel.size()==3 and streets.coverage.square_panel[0].reach==30.,"All three original mast heads cover the square")
    for station in streets.coverage:
        g.mission.held[station] = true
        t.expect(not streets.watching(g,station,feet),"A held feed cannot record the landing")
