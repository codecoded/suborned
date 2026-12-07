extends RefCounted

# Verify a loaded foot against fixed world coordinates on each kind of
# Harbour stair. A ramp animation can keep contact but slide an entire tread.
func inspect(t,id,flight,terrace,down):
    var p=t.g.people
    var actor=p.nodes[id]
    var anim=p.animations[id]
    var feet=p.motion.feet[id]
    var skeleton=feet.get_skeleton()
    var ankle=skeleton.find_bone("LeftFoot")
    var direction=flight.direction*(-1. if down else 1.)
    var terms=p.motion.GAITS.data.operatives[int(id)]
    var tread=flight.run/float(flight.count)
    var rise=flight.rise/float(flight.count)
    var mid=2.+(1. if float(terms.entry_phase)>=.5 else 0.)
    var kind="step_down" if down else "step_up"
    var marks=PackedVector3Array()
    var worst_phase=0.
    for shift in [0.,.17,1.]:
        var q=.14+shift
        var offset=(mid+2.*q*(-1. if down else 1.))*tread
        if down: offset+=2.*tread
        var pos=flight.foot+flight.direction*offset
        actor.position=Vector3(pos.x,flight.base+offset*rise/tread+.025,pos.y)
        actor.rotation.y=atan2(direction.x,direction.y)
        feet.active=false
        p.motion.advance(p,id,kind,.03,1./30.,t.g)
        var expected=fposmod(q,1.)
        var actual=anim.current_animation_position/anim.current_animation_length
        worst_phase=maxf(worst_phase,absf(expected-actual))
        # Manual scene stepping in --office-test bypasses the renderer's normal
        # modifier callback. Apply it to the same imported pose that will render.
        feet._process_modification_with_delta(0.)
        marks.append(skeleton.to_global(skeleton.get_bone_global_pose(ankle).origin))
    var travel=marks[2]-marks[0]
    var goal=Vector3(direction.x*tread,(-1. if down else 1.)*rise,direction.y*tread)*2.
    var name="%s %s %s"%[p.L.CREW[int(id)],"Records" if terrace else "gallery",kind]
    t.expect(worst_phase<.004,name+" samples motion from the travelled distance")
    t.expect(marks[0].distance_to(marks[1])<.028,name+" keeps the loaded ankle over the same stone")
    t.expect(travel.distance_to(goal)<.026,name+" lands on its next alternating tread")
    return marks[0].distance_to(marks[1])

func run(t):
    var p=t.g.people
    var worst=0.
    for i in 4:
        var id=str(i)
        var feet=p.motion.feet[id]
        for terrace in [true,false]:
            if terrace:
                p.trips.erase(id)
                p.nodes[id].position=p.place(Vector2(0,.68))
            else:
                p.trips[id]={"lift":p.nav.levels.lifts.size(),"source":0,"target":1,"stage":"riding"}
            var flight=feet.section(p,id)
            t.expect(not flight.is_empty(),"Survey a real Harbour flight")
            if flight.is_empty(): continue
            for down in [false,true]:
                worst=maxf(worst,inspect(t,id,flight,terrace,down))
        p.trips.erase(id)
    print("HARBOUR STAIR PLANTS · maximum loaded ankle travel %.1f mm"%(worst*1000.))
    t.reset()
