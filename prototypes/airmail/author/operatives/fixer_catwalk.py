"""Two consecutive steps of Mixamo Catwalk Walk, fitted to Fixer's v158 costume."""
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation

from captured_stride import palm_frame
from motion_rig import AXES, align, turn, unit

X, Y, Z = AXES


def cycle(values):
    count = len(values)
    return CubicSpline(np.arange(count + 1) / count, np.concatenate((values, values[:1])), bc_type="periodic")


class CatwalkTake:
    def __init__(self, rig):
        self.rig = rig
        self.rest = rig.asset.pose(None)
        with np.load(Path(__file__).with_name("fixer_catwalk_take.npz")) as archive:
            names = list(archive["names"])
            rotations = archive["rotations"]
            hips = archive["hips"].astype(float)
        self.joints = [j for j in rig.asset.order if rig.asset.nodes[j].get("name") in names]
        slots = [names.index(rig.asset.nodes[j]["name"]) for j in self.joints]
        fitted = [Rotation.from_quat(rotations[:, i]) for i in slots]
        centre = [r.mean() for r in fitted]
        changes = np.stack([(r * m.inv()).as_rotvec() for r, m in zip(fitted, centre)], axis=1)
        # Keep the performer's phrasing and unequal arm swings. Reduce the hip
        # hike and twist nearest the belt, easing back to her full motion at the ribs.
        for name, gains in (("Hips", (.92, .81, .63)), ("Spine", (.96, .90, .78))):
            changes[:, self.joints.index(rig.asset.names[name])] *= gains
        self.turns = cycle(changes)
        self.neutral = np.stack([m.as_matrix() for m in centre]) @ self.rest.basis[self.joints]
        # The model drifts to her right on the original runway. Centre the
        # neutral belt along the actual navigation line, keeping its keyed turns.
        pelvis = self.joints.index(rig.hip)
        lateral = self.rest.xyz[rig.legs[0][0]]-self.rest.xyz[rig.legs[1][0]]
        across = self.neutral[pelvis] @ self.rest.basis[rig.hip].T @ lateral
        self.neutral[pelvis] = (turn(Z,-np.arctan2(across[1],across[0])) @
                                turn(Y,np.arctan2(across[2],across[0])) @ self.neutral[pelvis])
        # Keep the slow transfer over the supporting shoe. Navigation already
        # supplies forward travel, so moderate the catwalk's changes in speed.
        other_step = cycle(hips)((np.arange(len(hips))/len(hips)+.5)%1.) * [-1.,1.,1.]
        self.root = cycle((.73*hips+.27*other_step) * [1.85, 1., .42])
        self.gloves = [(rig.asset.names[s+"IndexProximal"], rig.asset.names[s+"LittleProximal"])
                       for s in ("Left","Right")]
        self.fingers = [j for j in self.joints if rig.asset.nodes[j]["name"].endswith(("Proximal","Intermediate","Distal"))]
        # Keep the secondary keys from her own ponytail alongside the mocap samples.
        hair = rig.asset.names["HairTail_0_0"]
        times = rig.asset.tracks("walk")[hair, "rotation"][0].astype(float)
        self.hair_seconds = times[-1]
        self.duration = 1.
        self.keys = np.unique(np.r_[np.arange(len(hips)) / len(hips), times / times[-1], 1.])

    def pose(self, phase):
        u = phase % 1.
        pose = self.rig.asset.pose("walk", u * self.hair_seconds)
        relaxed = pose.rot[self.fingers].copy()
        hip = self.rig.hip
        pose.move(hip, self.rest.xyz[hip] + self.root(u) - pose.xyz[hip])
        basis = Rotation.from_rotvec(self.turns(u)).as_matrix() @ self.neutral
        for joint, mat in zip(self.joints, basis):
            pose.orient(joint, mat)
        # Incline the ribs over the supporting leg. The gaze still follows the
        # take, while the head travels less side to side than the belt.
        spine, head = self.rig.spine, self.rig.head
        gaze = pose.basis[head].copy()
        offset = pose.xyz[head,0] - (.48*pose.xyz[hip,0] + self.rest.xyz[head,0])
        balance = .82*offset/(pose.xyz[head,1]-pose.xyz[spine,1])
        pose.orient(spine, turn(Z, balance) @ turn(X,.043) @ pose.basis[spine])
        pose.orient(head, gaze)
        # The source performer displays her fingers on the upswing. Retain a
        # smaller opening around the relaxed finger curl in Fixer's fitted gloves.
        fingers = pose.rot[self.fingers]
        delta = Rotation.from_matrix(relaxed @ fingers.transpose(0,2,1)).as_rotvec()
        pose.rot[self.fingers] = Rotation.from_rotvec(.55*delta).as_matrix() @ fingers
        for _, _, wrist in self.rig.arms:
            pose.subtree(wrist)
        self.relax_hands(pose)
        return pose

    def relax_hands(self, pose):
        for (arm, elbow, wrist), (index, little), side in zip(self.rig.arms, self.gloves, (1., -1.)):
            # The runway take throws one hand out and turns its palm almost
            # upwards. Keep the direction of that flourish within a street swing.
            drop = pose.xyz[arm,1] - pose.xyz[wrist,1]
            flare = max(0., side*(pose.xyz[wrist,0]-pose.xyz[arm,0])-.040)
            pose.orient(arm, turn(Z, -side*.65*flare/drop) @ pose.basis[arm])
            axis = unit(.5*(pose.xyz[index]+pose.xyz[little])-pose.xyz[wrist])
            across = pose.xyz[index]-pose.xyz[little]
            forearm = unit(pose.xyz[wrist]-pose.xyz[elbow])
            bend = Rotation.from_matrix(align(forearm, axis)).as_rotvec()
            direction = Rotation.from_rotvec(.25*bend).apply(forearm)
            neutral = unit(np.cross(axis, X))
            thumb = unit(across - axis*np.dot(across, axis))
            roll = np.arctan2(np.dot(axis,np.cross(neutral,thumb)), np.dot(neutral,thumb))
            edge = turn(direction, .31*np.tanh(roll/.90)) @ unit(np.cross(direction,X))
            target = palm_frame(edge, direction) @ palm_frame(across, axis).T
            pose.orient(wrist, target @ pose.basis[wrist])
