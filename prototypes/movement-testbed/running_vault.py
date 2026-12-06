"""Compose a forward, one-handed vault with an unarmed, travelling run on both sides."""
import math
import statistics
from dataclasses import dataclass

import bpy
from mathutils import Quaternion, Vector
from contacts import sample, set_time
from finish import linear_keys, sole
from surface_fit import joint

# The authored window contains takeoff, support and first landing, in source frames at 30 Hz.
# These are the two recordings the lab has actually inspected.
WINDOWS = {
    "761f98f3450e4979401b42521fdc79adcfb079720c9fb46956bb4f2b58151161": (7, 46, 15, 38, 1.15),
    "8c0a4d68645bbf398357303ba875ef9b51e0560dacae2f0b6be05f055db46167": (21, 57, 31, 49, 1.17),
}
RUN_FILE = "Medium_Run__c9ce78f7.fbx"
JUMP_FILE = "Unarmed_Jump_Running__c9ceed14.fbx"
JUMP_WINDOW = (3, 36, 11, 26, 1.13)
FPS = 30


@dataclass
class Pose:
    hips: Vector
    rotations: dict
    feet: tuple
    soles: tuple


def smooth(value):
    t = max(0., min(1., value))
    return t * t * (3. - 2. * t)


def ground_transition(arm, mesh, regions, first, last, axes):
    # The two source recordings have different ground heights. At a blended
    # landing, sample the actual boot between keys before adjusting the pelvis.
    lifts = {f:0. for f in range(first-2, last+3)}
    for sub in range(4*first, 4*last+1):
        t = sub/4
        set_time(bpy.context.scene, t)
        skin = sample(mesh,regions)
        sole_z = min(skin[side+"Boot"][:,2].min() for side in ("left","right"))
        if sole_z >= 0.:
            continue
        for f in range(math.floor(t)-2,math.ceil(t)+3):
            weight = smooth((2.5-abs(f-t))/1.5)
            lifts[f] = max(lifts.get(f,0.), (.002-sole_z)*weight)
    hip = arm.pose.bones["Hips"]
    for f, lift in lifts.items():
        if lift > 0.:
            bpy.context.scene.frame_set(f)
            hip.location += axes @ Vector((0.,0.,lift))
            hip.keyframe_insert("location", frame=f, group="Hips")


def read_poses(arm, mesh, regions, action, times, names, straighten=False):
    poses = []
    arm.animation_data.action = action
    rest = (arm.matrix_world @ arm.data.bones["Hips"].matrix_local).to_quaternion()
    for time in times:
        f = math.floor(time)
        bpy.context.scene.frame_set(f, subframe=time-f)
        hips = joint(arm, "Hips")
        q = {n: arm.pose.bones[n].rotation_quaternion.copy() for n in names}
        feet = tuple(joint(arm, side+"Foot") - hips for side in ("Left", "Right"))
        if straighten:
            # Remove the recorded turn about the vertical axis. Keep the bank and tuck.
            # The two transverse axes share a heading even while one shoulder dips to plant.
            across = Vector((0., 0., 0.))
            for part in ("UpperLeg", "UpperArm"):
                axis = joint(arm, "Left"+part) - joint(arm, "Right"+part)
                axis.z = 0.
                across += axis.normalized()
            angle = math.atan2(across.y, across.x)
            turn = Quaternion((0, 0, 1), -angle)
            q["Hips"] = rest.inverted() @ turn @ rest @ q["Hips"]
            feet = tuple(turn @ foot for foot in feet)
        skin = sample(mesh, regions)
        soles = tuple(sole(skin[side+"Boot"]) for side in ("left", "right"))
        poses.append(Pose(hips, q, feet, soles))
    return poses


class Stride:
    def __init__(self, poses):
        # The FBX repeats the opening pose at its final frame.
        if len(poses)<6 or max((a-b).length for a,b in zip(poses[0].feet,poses[-1].feet))>.035:
            raise ValueError("Supply a full unarmed stride cycle with matching opening and closing feet.")
        self.frames = poses[:-1]
        heights = [p.z for frame in self.frames for p in frame.soles]
        self.floor = min(heights)
        samples, steps = [], []
        for a, b in zip(poses, poses[1:]):
            heights = [(p.z + q.z)*.5 for p, q in zip(a.soles, b.soles)]
            side = heights.index(min(heights))
            # Moving the pelvis by this distance holds the weight-bearing sole in place.
            step = (b.soles[side].y - b.hips.y) - (a.soles[side].y - a.hips.y)
            if heights[side] < self.floor + .047 and step > .01:
                samples.append(step)
                steps.append(step)
            else:
                steps.append(None)
        if not samples:
            raise ValueError("The running cycle has no moving stance foot to measure.")
        typical = statistics.median(samples)
        # At toe-off the tip of the shoe rolls. Cap those brief outliers and carry
        # the stance speed across the airborne frames.
        self.steps = [max(typical*.72, min(typical*1.28, x)) if x is not None else typical for x in steps]
        self.step = statistics.mean(self.steps)

    def closest_phase(self, vault):
        def distance(i):
            return sum((a-b).length_squared for a, b in zip(self.frames[i].feet, vault.feet))
        return min(range(len(self.frames)), key=distance)


def running_vault(arm, mesh, regions, source, window, stride, names):
    first, last, supported, release, rate = window
    n = round((last-first)/rate)
    times = [first+(last-first)*i/n for i in range(n+1)]
    source_poses = read_poses(arm, mesh, regions, source, times, names, straighten=True)
    entry = stride.closest_phase(source_poses[0])
    exit_phase = stride.closest_phase(source_poses[-1])
    period = len(stride.frames)
    lead = period+6
    end = lead+n
    total = end+period*3
    vault_floor = min(p.z for pose in source_poses[:3]+source_poses[-3:] for p in pose.soles)
    hips_bone = arm.data.bones["Hips"]
    axes = (arm.matrix_world @ hips_bone.matrix_local).to_3x3().inverted()
    rest = arm.matrix_world @ hips_bone.head_local
    hip_basis = (arm.matrix_world @ hips_bone.matrix_local).to_quaternion()
    spine_basis = (arm.matrix_world @ arm.data.bones["Spine"].matrix_local).to_quaternion()
    hip_to_spine = hip_basis.inverted() @ spine_basis
    brace = stride.frames[3]
    arm.animation_data.action = None
    action = bpy.data.actions.new(source.name+" running vault")
    arm.animation_data.action = action
    previous = {}
    travel = 0.
    for f in range(total+1):
        i = min(n, max(0, f-lead))
        t = times[i]
        weight = smooth((t-first)/(supported-first))*smooth((last-t)/(last-release))
        phase = (entry+f-lead if t < (supported+release)*.5 else exit_phase+f-end) % period
        run = stride.frames[phase]
        vault = source_poses[i]
        # Both upper bodies use an unarmed push and release. Preserve the source's
        # takeoff and leg tuck while keeping Scout looking down the landing lane.
        body = {name:run.rotations[name].slerp(brace.rotations[name],weight) for name in names}
        for name in names:
            if name=="Hips" or any(part in name for part in ("Leg","Foot","Toes")):
                body[name] = run.rotations[name].slerp(vault.rotations[name],weight)
        lean = Quaternion((1,0,0),math.radians(26)*weight)
        bank = Quaternion((0,1,0),math.radians(-24)*weight)
        upright = hip_basis @ run.rotations["Hips"].slerp(brace.rotations["Hips"],weight)
        spine_world = bank @ lean @ upright @ hip_to_spine @ body["Spine"]
        body["Spine"] = hip_to_spine.inverted() @ (hip_basis @ body["Hips"]).inverted() @ spine_world
        for name in names:
            q = body[name]
            if name in previous:
                q.make_compatible(previous[name])
            previous[name] = q.copy()
            bone = arm.pose.bones[name]
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion", frame=f, group=name)
        pelvis = Vector((run.hips.x*(1-weight)+vault.hips.x*.28*weight,
                         -travel, (run.hips.z-stride.floor)*(1-weight) +
                         (vault.hips.z-vault_floor-.055)*weight))
        bone = arm.pose.bones["Hips"]
        bone.location = axes @ (pelvis-rest)
        bone.keyframe_insert("location", frame=f, group="Hips")
        travel += stride.steps[phase]*(1-weight) + stride.step*weight
    linear_keys(action)
    ground_transition(arm, mesh, regions, lead-2, end+2, axes)
    cycle_start = total-period
    return action, total+1, {
        "startS":cycle_start/FPS, "periodS":period/FPS, "advanceM":sum(stride.steps),
        "landedS":end/FPS, "speedMps":stride.step*FPS,
    }
