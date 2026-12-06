"""Check the wall lip, roof and final support on the same skinned Scout."""
import bpy
import numpy as np
from contacts import WALL, TOLERANCE, joint_checks, longest_contact, sample, set_time


def measure_wall(arm, mesh, frames, regions, hanging=False):
    scene = bpy.context.scene
    fps, height = scene.render.fps, WALL["height"]
    scene.frame_set(0)
    first = sample(mesh, regions)
    if hanging:
        # The first pose is already a hang. Register it on the lip just once.
        centre = np.concatenate([first["leftPalm"], first["rightPalm"]]).mean(axis=0)
        offset = np.array([0., centre[1], centre[2] - height])
    else:
        base = []
        for f in range(round(.3 * fps)):
            scene.frame_set(f)
            feet = sample(mesh, regions)
            base.append(min(feet[k][:, 2].min() for k in ("leftBoot","rightBoot")))
        # Authored run-up from the start mark to the near face, shared by both wall takes.
        offset = np.array([0., -2.80, min(base)])
    palms, hips, index, tightest = [], [], None, float("inf")
    boot_depth = 0.
    for sub in range((frames - 1) * 4 + 1):
        set_time(scene, sub / 4)
        skin = {key: vertices - offset for key, vertices in sample(mesh, regions).items()}
        pelvis = arm.matrix_world @ arm.pose.bones["Hips"].head
        hips.append([pelvis.x, pelvis.z, -pelvis.y])
        palm = np.concatenate([skin["leftPalm"], skin["rightPalm"]]).copy()
        # Distance to the top 20 cm-wide grip area. The ledge spans the wall width.
        surface = palm.copy()
        surface[:, 0] = np.clip(palm[:, 0], -WALL["width"] / 2, WALL["width"] / 2)
        surface[:, 1] = np.clip(palm[:, 1], -.20, 0)
        surface[:, 2] = height
        gaps = np.linalg.norm(palm - surface, axis=1)
        j = int(np.argmin(gaps))
        palms.append(gaps[j] <= TOLERANCE)
        if gaps[j] < tightest and frames*.8 < sub < frames*3.2:
            tightest = gaps[j]
            p, q = palm[j], surface[j]
            index = (sub / (4*fps), [[p[0],p[2],-p[1]], [q[0],q[2],-q[1]]])
        for key in ("leftBoot", "rightBoot"):
            foot = skin[key]
            inside = foot[(foot[:,2] < height) & (foot[:,1] < 0) &
                          (foot[:,1] > -WALL["depth"]) & (abs(foot[:,0]) < WALL["width"]*.5)]
            if len(inside):
                # Shortest exit through either the front face or the roof.
                boot_depth = max(boot_depth, float(np.minimum(-inside[:,1],height-inside[:,2]).max()))
    soles = {k: float(skin[k][:,2].min() - height) for k in ("leftBoot","rightBoot")}
    roof = {k: float(np.mean((skin[k][:,1] <= 0) & (skin[k][:,1] >= -WALL["depth"])))
            for k in soles}
    return {"frames":frames, "fps":fps, "duration":(frames-1)/fps,
            "stageOffset":[-offset[0],-offset[2],offset[1]], "hanging":hanging,
            "lipContactS":round(longest_contact(palms, 4*fps),3),
            "lateralM":round(hips[-1][0]-hips[0][0],3),
            "verticalM":round(hips[-1][1]-hips[0][1],3),
            "finalSoleToRoofM":soles, "finalRoofCoverage":roof,
            "bootPenetrationM":round(boot_depth,3), "atRailS":index[0],
            "bootCheck":{"points":index[1]},
            "jointChecks":joint_checks(arm,[0,frames//2,index[0]*fps,frames-1],fps)}
