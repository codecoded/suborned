"""Extract periodic stride landmarks from CMU Graphics Lab BVHs (120 Hz, Y up)."""
import argparse
from io import StringIO
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

SIDES = ("Left", "Right")
JOINTS = ["Hips", "Spine", "Neck", "Head"] + [
    side + name for side in SIDES for name in
    ("UpLeg", "Leg", "Foot", "ToeBase", "Arm", "ForeArm", "Hand", "HandIndex1", "ToeEnd")
]
JOINTS.extend(("LThumbEnd","RThumbEnd"))
INDEX = {name: i for i, name in enumerate(JOINTS)}
METRES = .0254 / .45
# BVH conversion of the CMU recordings by Bruce Hahne.
TAKES = {
    "scout_walk": "07_02", "scout_run": "78_12",
    "fixer_walk": "08_03", "fixer_run": "104_48",
    "tech_walk": "07_01", "tech_run": "141_01",
    "enforcer_walk": "02_01", "enforcer_run": "104_37",
}


def read_bvh(path):
    hierarchy, motion = path.read_text().split("MOTION")
    names, parents, offsets, channels, stack = [], [], [], [], []
    for line in hierarchy.splitlines():
        parts = line.split()
        if not parts:
            continue
        if parts[0] in ("ROOT", "JOINT", "End"):
            parent = stack[-1] if stack else -1
            name = parts[1] if parts[0] != "End" else names[parent] + "End"
            names.append(name)
            parents.append(parent)
            offsets.append([0., 0., 0.])
            channels.append([])
        elif parts[0] == "{":
            stack.append(len(names)-1)
        elif parts[0] == "}":
            stack.pop()
        elif parts[0] == "OFFSET":
            offsets[stack[-1]] = [float(v) for v in parts[1:]]
        elif parts[0] == "CHANNELS":
            channels[stack[-1]] = parts[2:]
    lines = motion.strip().splitlines()
    dt = float(lines[1].split(":")[-1])
    data = np.loadtxt(StringIO("\n".join(lines[2:])))
    n = len(data)
    xyz = np.empty((n, len(names), 3))
    basis = np.empty((n, len(names), 3, 3))
    cursor = 0
    for j, keys in enumerate(channels):
        displacement = np.tile(offsets[j], (n, 1))
        angles, axes = [], ""
        for key in keys:
            if key.endswith("position"):
                displacement[:, "XYZ".index(key[0])] += data[:, cursor]
            else:
                angles.append(data[:, cursor])
                axes += key[0]
            cursor += 1
        local = Rotation.from_euler(axes, np.array(angles).T, degrees=True).as_matrix() if axes else np.eye(3)
        parent = parents[j]
        if parent < 0:
            xyz[:, j] = displacement
            basis[:, j] = local
        else:
            basis[:, j] = basis[:, parent] @ local
            xyz[:, j] = xyz[:, parent] + np.einsum("nij,nj->ni", basis[:, parent], displacement)
    assert cursor == data.shape[1]
    order = [names.index(name.replace("ToeEnd", "ToeBaseEnd")) for name in JOINTS]
    return xyz[:, order] * METRES, dt


def normalize_heading(points):
    root = points[:, INDEX["Hips"]]
    direction = root[-1]-root[0]
    direction[1] = 0.
    direction /= np.linalg.norm(direction)
    lateral = np.cross([0., 1., 0.], direction)
    if np.mean((points[:, INDEX["LeftUpLeg"]] - points[:, INDEX["RightUpLeg"]]) @ lateral) < 0:
        raise ValueError("Capture faces away from its direction of travel")
    return points @ np.column_stack((lateral, [0., 1., 0.], direction))


def extract(path, running):
    points, dt = read_bvh(path)
    points = normalize_heading(points)
    root = points[:, 0]
    relative = points - root[:, None]
    # Choose endpoints from repeated whole-body poses, with matching velocities.
    # This also works for short takes whose first left heel strike precedes frame zero.
    vel = np.gradient(relative, axis=0)
    lo, hi = (.54, .90) if running else (.80, 1.36)
    best = None
    for lag in range(round(lo/dt), min(len(root)-9, round(hi/dt))):
        margin = min(10, (len(root)-lag)//3)
        starts = np.arange(margin, len(root)-lag-margin)
        if len(starts) == 0:
            continue
        ends = starts+lag
        residual = relative[ends]-relative[starts]
        trend = vel[ends]-vel[starts]
        # Choose the body cycle independently of finger movement.
        scores = np.mean((residual**2+(trend*5.)**2)[:, :INDEX["LThumbEnd"]], axis=(1, 2))
        i = np.argmin(scores)
        if best is None or scores[i] < best[0]:
            best = scores[i], starts[i], ends[i]
    _, start, end = best
    lag = end-start
    travel = root[end] - root[start]
    # Remove the navigation displacement, leave the performer's pelvis recoil and sway.
    travel[1] = 0.
    all_local = points - (np.arange(len(points))-start)[:, None, None]/lag*travel
    loop = all_local[start:end+1].copy()
    # Blend neighbouring real steps on both sides of this boundary. Both the value and
    # the velocity at the seam are now shared, without pausing on a duplicate pose.
    width = min(round(.14*lag), start, len(points)-1-end)
    for d in range(-width, width+1):
        weight = .5+.5*np.sin(np.pi*d/(2*width))
        sample = (1-weight)*all_local[end+d] + weight*all_local[start+d]
        loop[d % lag] = sample
    loop[-1] = loop[0]
    # Rotate the cycle to the left heel's forward reach. All characters can blend
    # between walk, run and armed variants on the same foot.
    foot = INDEX["LeftFoot"]
    strike = int(np.argmax(loop[:-1, foot, 2]-loop[:-1, 0, 2]))
    spline = CubicSpline(np.arange(lag+1), loop, bc_type="periodic")
    sample = spline((strike+np.arange(48)*lag/48.) % lag)
    sample[:, :, (0, 2)] -= sample[:, :1, (0, 2)].mean(axis=0)
    return sample.astype("f4"), (start, end, strike, lag*dt, travel[2])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path, help="Directory of original subject_take.bvh files")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    archive = {}
    for gait, take in TAKES.items():
        poses, meta = extract(args.sources/(take+".bvh"), gait.endswith("run"))
        archive[gait] = poses
        archive[gait + "_metres"] = np.float32(meta[-1])
        print(gait, take, "start / end / strike / seconds / metres", np.round(meta, 3))
    np.savez_compressed(args.output, **archive)
