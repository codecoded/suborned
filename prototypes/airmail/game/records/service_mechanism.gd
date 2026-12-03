extends RefCounted

const LIFT_BAR=Vector3(0,-.142,.595)*1.05
var wheels=[]
# Physical radii from the original wheel profiles, in metres.
const TYRES={"Runner":Vector2(.150,.067),"Porter":Vector2(.35175,.10815),"Clerk":Vector2(.0891,.0891)}
var bones
var head
var flag
var hatch
var deck
var deck_rest=Vector3.ZERO
var links=[]
var upper
var fore
var hand
var bowl
var role

func _init(skeleton,kind,axle_z):
    bones=skeleton
    role=kind
    for i in bones.get_bone_count():
        var part=String(bones.get_bone_name(i))
        if "Wheel" in part or "Caster" in part:
            var rest=bones.get_bone_rest(i).origin
            var passive=absf(rest.z-axle_z)>.02
            var radius=TYRES[role].y if passive else TYRES[role].x
            wheels.append({"bone":i,"radius":radius,"x":rest.x,"trail":rest.z-axle_z,
                "passive":passive,"roll":0.,"last_roll":0.,"steer":0.,"last_steer":0.})
    head=bones.find_bone(role+"_Head")
    flag=bones.find_bone("Runner_Flag")
    hatch=bones.find_bone("Runner_Hatch")
    deck=bones.find_bone("Porter_Deck")
    if deck>=0:
        deck_rest=bones.get_bone_rest(deck).origin
        links=[bones.find_bone("Porter_LinkLower"),bones.find_bone("Porter_LinkUpper")]
    upper=bones.find_bone("Clerk_PickUpper")
    fore=bones.find_bone("Clerk_PickFore")
    hand=bones.find_bone("Clerk_PickHand")
    bowl=bones.find_bone("Clerk_BowlFore")

# A tyre one wheelbase out on the bend travels farther than the inside tyre.
# A free caster can also roll backwards rather than snap through half a turn.
func roll(metres,yaw_delta,dt):
    for w in wheels:
        w.last_roll=w.roll
        w.last_steer=w.steer
        var longitudinal=metres-yaw_delta*w.x
        var lateral=yaw_delta*w.trail
        if w.passive and absf(lateral)+absf(longitudinal)>.00001:
            var error=wrapf(atan2(lateral,longitudinal)-w.steer,-PI*.5,PI*.5)
            w.steer+=clampf(error,-8.*dt,8.*dt)
        var facing=(w.last_steer+w.steer)*.5
        w.roll+=(longitudinal*cos(facing)+lateral*sin(facing))/w.radius

func pose(alpha,stroke):
    for w in wheels:
        var steer=lerpf(w.last_steer,w.steer,alpha)
        var angle=fmod(lerpf(w.last_roll,w.roll,alpha),TAU)
        bones.set_bone_pose_rotation(w.bone,Quaternion(Vector3.UP,steer)*Quaternion(Vector3.RIGHT,angle))
    if flag>=0:
        bones.set_bone_pose_rotation(flag,Quaternion(Vector3.RIGHT,deg_to_rad(-59.)*(1.-stroke)))
        bones.set_bone_pose_rotation(hatch,Quaternion(Vector3.RIGHT,deg_to_rad(-40.)*stroke))
    if deck>=0:
        var lift=Quaternion(Vector3.RIGHT,deg_to_rad(-21.)*stroke)
        for link in links:bones.set_bone_pose_rotation(link,lift)
        bones.set_bone_pose_position(deck,deck_rest+lift*LIFT_BAR-LIFT_BAR)
    if upper>=0:
        rotate_degrees(upper,Vector3(-14.,0.,-9.)*stroke)
        rotate_degrees(fore,Vector3(-23.,0.,5.)*stroke)
        rotate_degrees(hand,Vector3(18.,13.,0.)*stroke)
        rotate_degrees(bowl,Vector3(-4.,0.,0.)*stroke)
    if role=="Clerk":rotate_degrees(head,Vector3(4.*(1.-stroke),9.-16.*stroke,0.))
    else:rotate_degrees(head,Vector3(0.,9.*stroke,0.))

func rotate_degrees(index,angles):
    bones.set_bone_pose_rotation(index,Quaternion.from_euler(angles*(PI/180.)))
