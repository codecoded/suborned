extends RefCounted
## Measure actual bone transforms in the played pose, independently of the baker.
var previous={}
var sockets={}
var bend=0.
var roll=0.
var wrist_step=0.
var sleeve_step=0.
var grip_turn=0.
var grip_travel=0.
var brace_upturned=false

func measure(t:float,cast,set):
    for actor in [cast.fixer,cast.clerk,cast.porter,cast.driver]:
        for side in ["Left","Right"]:
            var key=String(actor.model.name)+side
            var id=actor.solver.bones[side+"Hand"]
            var rest=actor.rig.get_bone_rest(id)
            var wrist=actor.rig.get_bone_pose_rotation(id).normalized()
            var sleeve=actor.rig.get_bone_pose_rotation(actor.solver.bones[side+actor.arms.lower]).normalized()
            var turn=(wrist*rest.basis.orthonormalized().get_rotation_quaternion().inverse()).normalized()
            var axis=rest.origin.normalized()
            bend=maxf(bend,rad_to_deg(axis.angle_to(Basis(turn)*axis)))
            var axial=2.*atan2(Vector3(turn.x,turn.y,turn.z).dot(axis),turn.w)
            roll=maxf(roll,rad_to_deg(absf(wrapf(axial,-PI,PI))))
            if previous.has(key):
                wrist_step=maxf(wrist_step,rad_to_deg(wrist.angle_to(previous[key][0])))
                sleeve_step=maxf(sleeve_step,rad_to_deg(sleeve.angle_to(previous[key][1])))
            previous[key]=[wrist,sleeve]
    # A stationary pinch point alone can hide an entire palm orbiting the file.
    if t>=2.88 and t<=4.48:
        var hand=cast.clerk.rig.global_transform*cast.clerk.solver.pose(cast.clerk.rig,"LeftHand")
        var brace=set.paper.global_transform.affine_inverse()*hand
        # On this left hand, -X points towards the thumb pad and inside palm.
        if -brace.basis.x.y>-.05 or brace.origin.y<.025: brace_upturned=true
    if t>=2.24 and t<=4.90: held(cast.clerk,"Right",set.pen)
    if t>=4.99 and t<=6.46: held(cast.clerk,"Left",set.paper)
    if t>=6.40 and t<=13.92: held(cast.porter,"Right",set.paper)
    if t>=13.85: held(cast.driver,"Left",set.paper)
    if t>=15.0 and t<=15.65: held(cast.driver,"Right",set.paper)
    if t>=17.49: held(cast.driver,"Right",set.receiver)

func held(actor,side:String,prop:Node3D):
    var key=[actor,side,prop]
    var hand=actor.rig.global_transform*actor.solver.pose(actor.rig,side+"Hand")
    var relative=prop.global_transform.affine_inverse()*hand
    if not sockets.has(key): sockets[key]=relative
    var first:Transform3D=sockets[key]
    grip_turn=maxf(grip_turn,rad_to_deg(relative.basis.get_rotation_quaternion().angle_to(first.basis.get_rotation_quaternion())))
    grip_travel=maxf(grip_travel,relative.origin.distance_to(first.origin))

func finish(fail):
    if sockets.size()!=6 or previous.size()!=8: fail.append("Incomplete wrist or closed-grip coverage")
    if brace_upturned: fail.append("Clerk steadies the sheet with her palm turned up or her wrist below the page")
    if bend>44. or roll>23.: fail.append("Wrist bend %.1f°, axial twist %.1f°"%[bend,roll])
    if wrist_step>11. or sleeve_step>22.: fail.append("Joint jumped in a 60 Hz frame: wrist %.1f°, sleeve %.1f°"%[wrist_step,sleeve_step])
    if grip_turn>4. or grip_travel>.009: fail.append("Closed hand moves on its prop: %.2f°, %.1f mm"%[grip_turn,grip_travel*1000.])
    print("Wrist audit · peak bend %.1f°, wrist twist %.1f°, wrist step %.1f° at 60 Hz, closed-grip change %.2f° / %.1f mm"%[bend,roll,wrist_step,grip_turn,grip_travel*1000.])
