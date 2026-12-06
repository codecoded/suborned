"""Measure the exported rig against Harbour's straight gallery grip in metres."""
import math
from vault_surface import inspect_flat
import bpy
import numpy as np

# The flat landing section in camera-court/massing/decks.js, including the grip radius.
RAIL = {"axisHeight": 0.96, "radius": 0.065, "lowerHeight": 0.40,
        "lowerRadius": 0.031, "halfSpan": 1.65}
BONNET = {"height": .82, "width": 1.7, "depth": 1.20}
TRUNK = {"height": .82, "width": 1.25, "depth": .60}
WALL = {"height": 2.30, "width": 3.60, "depth": 1.80}
TOLERANCE = 0.03


def skin_groups(mesh):
    groups = {g.index: g.name for g in mesh.vertex_groups}
    regions = {"leftBoot": [], "rightBoot": [], "rightPalm": [], "leftPalm": []}
    for v in mesh.data.vertices:
        weights = {groups[g.group]: g.weight for g in v.groups}
        for side in ("Left", "Right"):
            if weights.get(side + "Foot", 0) + weights.get(side + "Toes", 0) >= .55:
                regions[side.lower() + "Boot"].append(v.index)
            if weights.get(side + "Hand", 0) >= .65:
                regions[side.lower() + "Palm"].append(v.index)
    if any(not ids for ids in regions.values()):
        raise ValueError("Scout needs skinned vertices for her right palm and both boots.")
    return {key: np.array(ids) for key, ids in regions.items()}


def sample(mesh, regions):
    evaluated = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    verts = evaluated.data.vertices
    xyz = np.empty(len(verts) * 3, dtype=np.float32)
    verts.foreach_get("co", xyz)
    matrix = np.array(evaluated.matrix_world)
    world = xyz.reshape(-1, 3) @ matrix[:3, :3].T + matrix[:3, 3]
    return {name: world[indices] for name, indices in regions.items()}


def set_time(scene, frame):
    whole = math.floor(frame)
    scene.frame_set(whole, subframe=frame - whole)


def course(arm, mesh, frame_count, regions):
    scene = bpy.context.scene
    fps = scene.render.fps
    hips = []
    approach = []
    for f in range(frame_count):
        scene.frame_set(f)
        hips.append(arm.matrix_world @ arm.pose.bones["Hips"].head)
        if f < round(.30 * fps):
            skin = sample(mesh, regions)
            approach.append(min(skin[key][:, 2].min() for key in ("leftBoot", "rightBoot")))
    apex = max(range(len(hips)), key=lambda i: hips[i].z)
    # A generic motion has no authored obstacle transform. Centre the rail at the highest
    # pelvis, independent of the palm and feet. Translate the whole take just once.
    return hips[apex], min(approach)


def longest_contact(times, hz):
    best = run = 0
    for close in times:
        run = run + 1 if close else 0
        best = max(best, run)
    return max(0., (best - 1) / hz)


def joint_checks(arm, frames, fps):
    checks = []
    for frame in sorted(set(frames)):
        set_time(bpy.context.scene, frame)
        joints = {}
        for name in ("Hips", "RightHand", "LeftFoot", "RightFoot"):
            pt = arm.matrix_world @ arm.pose.bones[name].head
            joints[name] = [pt.x, pt.z, -pt.y]
        checks.append({"time": frame / fps, "joints": joints})
    return checks


def measure(arm, mesh, count, regions, registered=None):
    scene = bpy.context.scene
    fps = scene.render.fps
    hz = fps * 4
    stage, base = course(arm, mesh, count, regions)
    offset = np.array([stage.x, stage.y, base])
    centre, radius, span = RAIL["axisHeight"], RAIL["radius"], RAIL["halfSpan"]
    plant, samples, approach, departure = [], [], None, None
    lowest = {"leftBoot": float("inf"), "rightBoot": float("inf")}
    worst_frame = {}
    marks = {}
    closest = float("inf")
    surfaces = []
    for sub in range((count - 1) * 4 + 1):
        set_time(scene, sub / 4)
        skin = {key: points - offset for key, points in sample(mesh, regions).items()}
        hips = arm.matrix_world @ arm.pose.bones["Hips"].head
        depth = stage.y - hips.y
        if approach is None:
            approach = depth
        departure = depth
        palm = skin["rightPalm"]
        surfaces.append(skin)
        # Distance to the upper semicircle of the finite grip, including its two edges.
        above = palm[:, 2] >= centre
        planar = np.where(above, abs(np.hypot(palm[:, 1], palm[:, 2] - centre) - radius),
                          np.hypot(abs(palm[:, 1]) - radius, palm[:, 2] - centre))
        gap = float(np.hypot(planar, np.maximum(0, abs(palm[:, 0]) - span)).min())
        closest = min(closest, gap)
        plant.append(gap <= TOLERANCE)
        for key in lowest:
            boot = skin[key]
            over = boot[(abs(boot[:, 0]) <= span) & (abs(boot[:, 1]) <= radius)]
            if len(over):
                top = centre + np.sqrt(np.maximum(0, radius**2 - over[:, 1]**2))
                index = int(np.argmin(over[:, 2] - top))
                clearance = float(over[index, 2] - top[index])
                if clearance < lowest[key]:
                    lowest[key] = clearance
                    worst_frame[key] = sub / 4
                    x, y, z = over[index]
                    marks[key] = [[x, z, -y], [x, top[index], -y]]
        if sub % 4 == 0:
            samples.append(round(gap, 4))
    worst = min(worst_frame, key=lowest.get) if worst_frame else None
    checks = joint_checks(arm, [0, count // 2, worst_frame.get(worst, 0), count - 1], fps)
    return {
        "frames": count, "fps": fps, "duration": (count - 1) / fps,
        "stageOffset": [-stage.x, -float(base), stage.y],
        "floorClearanceM": round(float(min(p[k][:, 2].min() for p in surfaces for k in lowest)), 4),
        "approachM": round(-approach, 3), "exitM": round(departure, 3),
        "rightPalmGapM": round(closest, 4),
        "rightPalmContactS": round(longest_contact(plant, hz), 4),
        "bootClearanceM": {k: round(v, 4) if math.isfinite(v) else None for k, v in lowest.items()},
        "atRailS": worst_frame[worst] / fps if worst else 0.,
        "bootCheck": {"boot": worst, "points": marks[worst]} if worst else None,
        "bonnet": inspect_flat(surfaces, BONNET, hz, TOLERANCE, longest_contact,
                               registered["bonnet"]["centerZ"] if registered else None),
        "trunk": inspect_flat(surfaces, TRUNK, hz, TOLERANCE, longest_contact,
                              registered["trunk"]["centerZ"] if registered else None),
        "jointChecks": checks,
        "palmGapByFrameM": samples, "sampleHz": hz, "toleranceM": TOLERANCE,
    }
