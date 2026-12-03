extends RefCounted

const Drive=preload("res://records/robot_drive.gd")
const Mechanism=preload("res://records/service_mechanism.gd")

func run(t):
    for bot in [t.g.runner.bots[0],t.g.runner.bots[1],t.g.runner.bots[2]]:
        var live=bot.rig
        var rig=Mechanism.new(live.bones,live.role,bot.drive.x)
        t.expect(rig.wheels.size()==3,live.role+" has three rolling contacts")
        rig.roll(1.,0.,1.)
        for w in rig.wheels:
            t.expect(absf(w.roll*w.radius-1.)<.0001,live.role+" tyre rolls exactly a metre")
        rig.roll(0.,.4,.25)
        for w in rig.wheels:
            if w.passive:t.expect(absf(w.steer)>.25,live.role+" caster swivels in a pivot")
            else:t.expect(absf((w.roll-w.last_roll)*w.radius+.4*w.x)<.0001,live.role+" differential tyre travel")
        rig.roll(0.,0.,.1)
        for w in rig.wheels:t.expect(w.roll==w.last_roll and w.steer==w.last_steer,"Parked wheel holds its pose")
        var close=bot.lods[0].mesh
        var play=bot.lods[1].mesh
        t.expect(close.surface_get_material(1)==play.surface_get_material(1) and
            close.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV]==play.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV],
            live.role+" keeps its original LED face at squad distance")
        for lod in bot.lods:
            t.expect(lod.skin and lod.get_node(lod.skeleton)==rig.bones and lod.mesh.get_surface_count()==2,
                live.role+" uses the same physical joints in both two-surface meshes")
            var used={}
            for s in lod.mesh.get_surface_count():
                var arrays=lod.mesh.surface_get_arrays(s)
                for i in range(0,arrays[Mesh.ARRAY_BONES].size(),4):
                    used[lod.skin.get_bind_name(arrays[Mesh.ARRAY_BONES][i])]=true
            for w in rig.wheels:t.expect(used.has(rig.bones.get_bone_name(w.bone)),live.role+" tyre has bound geometry in "+str(lod.name))
        rig.pose(1.,1.)
        if rig.deck>=0:t.expect(rig.bones.get_bone_pose_position(rig.deck).y>rig.deck_rest.y+.19,"Porter lifts the level deck")
        if rig.hatch>=0:t.expect(rig.bones.get_bone_pose_rotation(rig.hatch).get_angle()>.6,"Courier opens its hatch at a stop")
        if rig.fore>=0:t.expect(rig.bones.get_bone_pose_rotation(rig.fore).get_angle()>.35,"Clerk reaches with its jointed arm")
        live.pose(1.,bot.stroke)

    # From rest, make a right-angle departure and a stop. Wheel travel and body
    # orientation must describe the same motion through every 15 Hz step.
    var origin=Vector2(23.,93.)
    var finish=origin+Vector2.RIGHT*3.
    var profile=Drive.DRIVE.Porter
    var bot={"drive":profile,"yaw":0.,"axle":origin,"at":origin-Vector2.DOWN*profile.x,
        "speed":0.,"turn":0.,"travel":0.,"pace":.96,"radius":1.13,"blocked":0.,
        "path":PackedVector2Array([finish]),"stops":[finish],"index":0}
    var max_slip=0.
    var max_gain=0.
    for tick in 180:
        if bot.path.is_empty():break
        var axle=bot.axle
        var yaw=bot.yaw
        var speed=bot.speed
        Drive.step(bot,t.g.runner.STEP,t.g.people,[])
        max_gain=maxf(max_gain,bot.speed-speed)
        var tangent=Drive.forward((yaw+bot.yaw)*.5)
        max_slip=maxf(max_slip,absf(tangent.cross(bot.axle-axle)))
    t.expect(bot.path.is_empty() and bot.speed==0. and bot.axle.distance_to(finish)<.013,"Steer, brake and stop at the working position")
    t.expect(max_slip<.00002 and max_gain<=profile.y*t.g.runner.STEP+.00001,"Porter accelerates along its rolling axis")

    bot.path=PackedVector2Array([bot.axle,bot.axle+Drive.forward(bot.yaw)*2.])
    var before_corner=bot.axle
    Drive.step(bot,t.g.runner.STEP,t.g.people,[])
    t.expect(bot.axle!=before_corner,"Passing an intermediate waypoint keeps the wheels moving")

    var machine=t.g.runner.bots[1]
    var camera=t.g.camera
    var previous_camera=camera.position
    camera.position=machine.body.position+Vector3.UP*100.
    t.g.runner.kit.pose(machine,.5,t.g.people,camera)
    machine.body.rotation.y+=1.
    camera.position=t.g.people.place(machine.at)+Vector3.UP*26.
    t.g.runner.kit.pose(machine,.5,t.g.people,camera)
    var expected=lerpf(machine.previous_yaw,machine.yaw,.5)
    t.expect(machine.tier==1 and absf(angle_difference(machine.body.rotation.y,expected))<.001,
        "A returning squad silhouette takes its current simulated heading on the first frame")
    camera.position=previous_camera
    t.g.runner.kit.pose(machine,1.,t.g.people,camera)

    var shell=Node3D.new()
    var patrol=t.g.runner.Balance.new(shell,t.g.runner.kit.paint,t.g.runner.kit.amber_display)
    var before=patrol.spin
    patrol.roll(0.,.4,.1)
    t.expect((Quaternion(Vector3.UP,.4)*patrol.spin).angle_to(before)<.001,"Patrol pivot leaves its drive ball still on the pavement")
    var before_travel=patrol.spin
    patrol.roll(.2,0.,.1)
    t.expect(absf(patrol.spin.angle_to(before_travel)-1.)<.001,"A 20 cm patrol step rolls the ball one radian")
    shell.free()
