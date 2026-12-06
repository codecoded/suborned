"""Fit skinned limbs to the solid surfaces at authoring time."""
import math
import bpy
import numpy as np
from mathutils import Vector
from contacts import BONNET, WALL, sample
from finish import linear_keys


def joint(arm, name):
    return arm.matrix_world @ arm.pose.bones[name].head


def aim(arm, bone, child, goal, frame):
    pb = arm.pose.bones[bone]
    world = arm.matrix_world @ pb.matrix
    v = joint(arm, child) - world.translation
    w = goal - world.translation
    if min(v.length,w.length) < .00001:
        return
    current = pb.rotation_quaternion.copy()
    # Rotating the bone in world space swings its tail without changing its roll.
    transform = v.rotation_difference(w).to_matrix().to_4x4() @ world
    transform.translation = world.translation
    pb.matrix = arm.matrix_world.inverted() @ transform
    q = pb.rotation_quaternion.copy()
    q.make_compatible(current)
    pb.rotation_quaternion = q
    pb.keyframe_insert("rotation_quaternion", frame=frame, group=bone)
    bpy.context.view_layer.update()


def solve(arm, chain, shift, frame):
    end = arm.pose.bones[chain[2]]
    orientation = end.matrix.copy()
    previous = end.rotation_quaternion.copy()
    a,b,c = [joint(arm,n) for n in chain]
    target = c + Vector(shift)
    along = target - a
    length1, length2 = (b-a).length, (c-b).length
    span = max(abs(length1-length2)+.0001, min(along.length, length1+length2-.0001))
    axis = along.normalized()
    bend = (b-a) - axis * (b-a).dot(axis)
    if bend.length < .00001:
        return
    eccentricity = (length1**2 - length2**2 + span**2)/(2*span)
    pivot = a + axis*eccentricity + bend.normalized()*math.sqrt(max(0.,length1**2-eccentricity**2))
    aim(arm,chain[0],chain[1],pivot,frame)
    aim(arm,chain[1],chain[2],a+axis*span,frame)
    orientation.translation = end.matrix.translation
    end.matrix = orientation
    rotation = end.rotation_quaternion.copy()
    rotation.make_compatible(previous)
    end.rotation_quaternion = rotation
    end.keyframe_insert("rotation_quaternion",frame=frame,group=chain[2])
    bpy.context.view_layer.update()


def fit_bonnet(arm, mesh, regions, base, frames, raw_report):
    scene = bpy.context.scene
    action = base.copy()
    action.name = "Bonnet vault with planted hand"
    arm.animation_data.action = action
    lateral, vertical, forward = raw_report["stageOffset"]
    center_z = raw_report["bonnet"]["centerZ"]
    width, depth, height = BONNET["width"]/2, BONNET["depth"]/2, BONNET["height"]
    # Blender is Z-up and moves along -Y. Convert the stationary fixture into rig space.
    cx, cy, top = -lateral, forward-center_z, height-vertical
    plans = []
    wrist = []
    for f in range(frames):
        scene.frame_set(f)
        skin=sample(mesh,regions)
        lifts={}
        for side in ("Left","Right"):
            foot=skin[side.lower()+"Boot"]
            over=foot[(abs(foot[:,0]-cx)<=width+.04)&(abs(foot[:,1]-cy)<=depth+.065)]
            lifts[side]=max(0.,top+.016-float(over[:,2].min())) if len(over) else 0.
        palm=skin["rightPalm"]
        vertex=palm[np.argmin(palm[:,2])]
        wrist.append(vertex)
        plans.append(lifts)
    # Pick the quiet portion of the reaching wrist while the hand is over the top.
    candidates=[]
    radius=3
    for f in range(radius+3,frames-radius-3):
        patch=np.array(wrist[f-radius:f+radius+1])
        if max(abs(patch[:,1]-cy))>=depth-.005 or max(abs(patch[:,0]-cx))>=width-.01:
            continue
        score=max(abs(patch[:,2]-top)) + np.ptp(patch[:,:2],axis=0).sum()
        candidates.append((score,f))
    if not candidates:
        raise ValueError("No supported palm-plant interval above the bonnet.")
    mid=min(candidates)[1]
    # Plant the same palm vertex for seven frames. Ease in and out over four more per side.
    scene.frame_set(mid)
    skin=sample(mesh,regions)
    tip=int(np.argmin(skin["rightPalm"][:,2]))
    anchor=skin["rightPalm"][tip].copy()
    anchor[2]=top+.005
    for f in range(frames):
        scene.frame_set(f)
        # Look ahead/behind the sole for the lift, so a toe is already raised at the lip.
        for side in ("Left","Right"):
            amount=max((plans[j][side]*(1-abs(j-f)/3) for j in range(max(0,f-2),min(frames,f+3))),default=0.)
            if amount>.0001:
                solve(arm,[side+"UpperLeg",side+"LowerLeg",side+"Foot"],(0,0,amount),f)
        distance=abs(f-mid)
        if distance<radius+5:
            weight=min(1.,(radius+5-distance)/5.)
            weight=weight*weight*(3-2*weight)
            actual=sample(mesh,regions)["rightPalm"][tip]
            solve(arm,["RightUpperArm","RightLowerArm","RightHand"],(anchor-actual)*weight,f)
    linear_keys(action)
    return action


def fit_wall(arm, mesh, regions, original, frames, report):
    """Move each boot the shortest distance out of the wall face or above the coping."""
    scene = bpy.context.scene
    action = original.copy()
    action.name = original.name + " fitted"
    arm.animation_data.action = action
    ox,oy,oz = report["stageOffset"]
    face = oz + .012
    top = WALL["height"] - oy + .012
    angles = np.linspace(0., math.pi/2, 13)
    directions = np.stack([np.cos(angles), np.sin(angles)],axis=1)
    plans = []
    for f in range(frames):
        scene.frame_set(f)
        skin = sample(mesh,regions)
        goals = {}
        for side in ("Left","Right"):
            boot = skin[side.lower()+"Boot"]
            inside = boot[(abs(boot[:,0]+ox)<WALL["width"]/2) & (boot[:,1]<face) & (boot[:,2]<top)]
            if not len(inside):
                goals[side] = np.zeros(2)
                continue
            distances = np.stack([face-inside[:,1],top-inside[:,2]],axis=1)
            # Every vertex must clear at least one of the two planes.
            costs = (distances[:,None,:] / np.maximum(directions[None,:,:],1e-8)).min(axis=2).max(axis=0)
            best = int(np.argmin(costs))
            goals[side] = directions[best]*costs[best]
        plans.append(goals)
    for f in range(frames):
        scene.frame_set(f)
        for side in ("Left","Right"):
            shift=np.max([plans[j][side]*(1-abs(j-f)/2.5)
                          for j in range(max(0,f-2),min(frames,f+3))],axis=0)
            if max(shift)>.0001:
                solve(arm,[side+"UpperLeg",side+"LowerLeg",side+"Foot"],(0.,shift[0],shift[1]),f)
    linear_keys(action)
    return action
