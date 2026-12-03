extends RefCounted

const MODEL=preload("res://records/patrol_service.glb")
const RADIUS=.20
const SPRING=TAU*1.5
var bones
var ball
var body
var spin=Quaternion.IDENTITY
var previous_spin=Quaternion.IDENTITY
var lean=Vector2.ZERO
var previous_lean=Vector2.ZERO
var lean_velocity=Vector2.ZERO
var speed=0.

func _init(shell,finish,display):
    var model=MODEL.instantiate()
    shell.add_child(model)
    bones=model.get_node("Skeleton3D")
    var mesh=bones.get_node("Patrol104")
    for s in mesh.mesh.get_surface_count():
        var screen=mesh.mesh.surface_get_material(s).resource_name=="PatrolDisplay"
        mesh.set_surface_override_material(s,display if screen else finish)
    ball=bones.find_bone("DriveBall")
    body=bones.find_bone("Balance")

func roll(metres,yaw_delta,dt):
    previous_spin=spin
    previous_lean=lean
    # In a pivot the shell turns over a stationary ball. During travel the
    # angular displacement is measured in the frame halfway through the turn.
    var half_turn=Quaternion(Vector3.UP,-yaw_delta*.5)
    spin=(half_turn*Quaternion(Vector3.RIGHT,metres/RADIUS)*half_turn*spin).normalized()
    var velocity=metres/dt
    var acceleration=(velocity-speed)/dt
    var target=Vector2(.035*velocity+.05*acceleration,-.18*velocity*yaw_delta/dt).limit_length(deg_to_rad(9.))
    speed=velocity
    var h=dt/3.
    for substep in 3:
        lean_velocity+=((target-lean)*SPRING*SPRING-2.*.62*SPRING*lean_velocity)*h
        lean+=lean_velocity*h

func pose(alpha,_stroke):
    var tilt=previous_lean.lerp(lean,alpha)
    bones.set_bone_pose_rotation(ball,previous_spin.slerp(spin,alpha))
    bones.set_bone_pose_rotation(body,Quaternion.from_euler(Vector3(tilt.x,0.,tilt.y)))
