"""Fit a running vault to a fixed support, using Scout's skinned palm and soles."""
import math
import bpy
import numpy as np
from mathutils import Quaternion, Vector
from contacts import BONNET, RAIL, sample
from finish import linear_keys
from surface_fit import joint, solve
from running_vault import smooth


def continuous_rotations(action):
    # q and -q are the same key pose. Blender's four scalar F-curves can pass
    # through the opposite pose between keys if successive IK solves disagree on sign.
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                groups = {}
                for curve in bag.fcurves:
                    if curve.data_path.endswith(".rotation_quaternion"):
                        groups.setdefault(curve.data_path,{})[curve.array_index] = curve
                for curves in groups.values():
                    previous = None
                    for keys in zip(*(curves[i].keyframe_points for i in range(4))):
                        q = Quaternion([k.co.y for k in keys])
                        if previous is not None and q.dot(previous)<0:
                            q.negate()
                            for key, value in zip(keys, q):
                                key.co.y = value
                        previous = q
                    for curve in curves.values():
                        curve.update()


def turn_bone(arm, bone, world_turn, frame):
    pb = arm.pose.bones[bone]
    world = arm.matrix_world @ pb.matrix
    target = world_turn.to_matrix().to_4x4() @ world
    target.translation = world.translation
    previous = pb.rotation_quaternion.copy()
    pb.matrix = arm.matrix_world.inverted() @ target
    q = pb.rotation_quaternion.copy()
    q.make_compatible(previous)
    pb.rotation_quaternion = q
    pb.keyframe_insert("rotation_quaternion", frame=frame, group=bone)
    bpy.context.view_layer.update()


def lean_to_support(arm, near, far, top, frame, gaze):
    # Bring the shoulder over the supporting hand. Pulling the wrist down alone
    # would leave a visible gap once the straight arm reaches its full length.
    shoulder = joint(arm, "RightUpperArm")
    approach = smooth((near+1.05-shoulder.y)/.80)
    release = smooth((shoulder.y-far+1.)/.90)
    weight = approach*release
    if weight < .001:
        return
    pivot = joint(arm, "Spine")
    delta = shoulder-pivot
    radius = math.hypot(delta.y, delta.z)
    if radius < .01:
        return
    # Pitch about the transverse axis into the reach, preserving the forward heading.
    desired_z = top+.31-pivot.z
    pitch = math.atan2(delta.z,-delta.y)-math.asin(max(-1.,min(1.,desired_z/radius)))
    pitch = min(math.radians(23), max(0.,pitch))*weight
    turn_bone(arm, "Spine", Quaternion((1,0,0),pitch), frame)
    # Keep the landing in sight as the trunk banks over the hand.
    head = (arm.matrix_world @ arm.pose.bones["Head"].matrix).to_quaternion()
    rotate = Quaternion().slerp(gaze @ head.inverted(), weight*.88)
    turn_bone(arm, "Neck", rotate, frame)


def plant(frames, center, halfwidth, halfdepth, top):
    # Choose one point that stays within reach as the shoulder passes it. Tracking
    # the wrist alone tends to choose a later, visibly unreachable position.
    radius = 4
    best = None
    for mid in range(radius+4, len(frames)-radius-4):
        shoulder, _, _, palm = frames[mid]
        if abs(shoulder[1]-center[1]) > halfdepth+.55:
            continue
        tip = int(np.argmin(palm[:, 2]))
        window = frames[mid-radius:mid+radius+1]
        shoulders = np.array([f[0] for f in window])
        lengths = np.array([f[2] for f in window])
        palms = np.array([f[3][tip] for f in window])
        offsets = palms - np.array([f[1] for f in window])
        for x in (shoulder[0]-.06, shoulder[0]-.16, palm[tip, 0]):
            x = np.clip(x, center[0]-halfwidth+.04, center[0]+halfwidth-.04)
            for y in np.linspace(center[1]-halfdepth, center[1]+halfdepth, 13):
                anchor = np.array([x, y, top+.004])
                reach = np.linalg.norm(anchor-offsets-shoulders, axis=1)
                overreach = np.maximum(0., reach-lengths+.018)
                effort = np.linalg.norm(anchor-palms, axis=1)
                cost = 8*max(overreach) + np.mean(effort) + .25*max(effort)
                if best is None or cost < best[0]:
                    best = (cost, mid, tip, anchor)
    if best is None:
        raise ValueError("No palm support within the course of this vault")
    return best[1:]


def reach_anchor(arm, wrist_goal, frame, weight):
    """Incline the torso until the planted wrist is within the arm's reach."""
    pivot=joint(arm,"Spine")
    shoulder,elbow,wrist=(joint(arm,n) for n in ("RightUpperArm","RightLowerArm","RightHand"))
    root_to_shoulder=shoulder-pivot
    root_to_goal=Vector(wrist_goal)-pivot
    reach=(elbow-shoulder).length+(wrist-elbow).length-.008
    r,d=root_to_shoulder.length,root_to_goal.length
    if d<.001 or (root_to_goal-root_to_shoulder).length<=reach: return
    permitted=math.acos(max(-1.,min(1.,(r*r+d*d-reach*reach)/(2.*r*d))))
    turn=min(math.radians(24),max(0.,root_to_shoulder.angle(root_to_goal)-permitted))
    axis=root_to_shoulder.cross(root_to_goal)
    if turn>.001 and axis.length>.001:
        turn_bone(arm,"Spine",Quaternion(axis.normalized(),turn*weight),frame)


def fit_running_surface(arm, mesh, regions, base, count, report, landed, rail=False):
    action = base.copy()
    action.name = base.name + (" rail" if rail else " bonnet")
    arm.animation_data.action = action
    bpy.context.scene.frame_set(0)
    gaze = Quaternion((1,0,0),math.radians(8)) @ (arm.matrix_world @ arm.pose.bones["Head"].matrix).to_quaternion()
    x, h, z = report["stageOffset"]
    if rail:
        center = (-x, z)
        width, depth = RAIL["halfSpan"], RAIL["radius"]
        top = RAIL["axisHeight"]+RAIL["radius"]-h
    else:
        center = (-x, z-report["bonnet"]["centerZ"])
        width, depth = BONNET["width"]/2, BONNET["depth"]/2
        top = BONNET["height"]-h
    frames, lifts = [], []
    for i in range(count):
        bpy.context.scene.frame_set(i)
        lean_to_support(arm, center[1]+depth, center[1]-depth, top, i, gaze)
        skin = sample(mesh, regions)
        a, b, c = (np.array(joint(arm, name)) for name in ("RightUpperArm", "RightLowerArm", "RightHand"))
        frames.append((a, c, np.linalg.norm(a-b)+np.linalg.norm(b-c), skin["rightPalm"]))
        feet = {}
        for side in ("Left", "Right"):
            boot = skin[side.lower()+"Boot"]
            over = boot[(abs(boot[:,0]-center[0]) < width+.035) &
                        (abs(boot[:,1]-center[1]) < depth+.11)]
            feet[side] = max(0., top+.065-min(over[:,2])) if len(over) else 0.
        lifts.append(feet)
    # A narrow box shares this plant on the same 0.82 m top. The gallery grip has
    # a rounded crown, on which the palm needs to land at the centre line.
    hand_span = 0. if rail else depth-.035
    mid, tip, anchor = plant(frames, center, width, hand_span, top)
    for i in range(count):
        bpy.context.scene.frame_set(i)
        recover = smooth((landed-i)/7)
        # The free arm opens for balance. The working elbow drives behind the
        # shoulder on release, then rejoins the opposite leg's running swing.
        for side, offset, weight in (
            ("Left", (.31,.11,-.10), smooth((i-mid+9)/6)*recover),
            ("Right", (-.11,.27,-.28), smooth((i-mid-3)/6)*recover),
        ):
            if weight > .001:
                shoulder = np.array(joint(arm,side+"UpperArm"))
                hand = np.array(joint(arm,side+"Hand"))
                solve(arm,[side+"UpperArm",side+"LowerArm",side+"Hand"],(shoulder+offset-hand)*weight,i)
        for side in ("Left", "Right"):
            lift = max(lifts[j][side]*(1-abs(j-i)/3) for j in range(max(0,i-2),min(count,i+3)))
            if lift > .0001:
                solve(arm, [side+"UpperLeg",side+"LowerLeg",side+"Foot"], (0,0,lift), i)
        dist = abs(i-mid)
        if dist < 9:
            weight = min(1., (9-dist)/5)
            weight *= weight*(3-2*weight)
            contact = sample(mesh, regions)["rightPalm"][tip]
            reach_anchor(arm,np.array(joint(arm,"RightHand"))+anchor-contact,i,weight)
            contact = sample(mesh, regions)["rightPalm"][tip]
            solve(arm, ["RightUpperArm","RightLowerArm","RightHand"], (anchor-contact)*weight, i)
    continuous_rotations(action)
    linear_keys(action)
    return action, float(z-anchor[1])
