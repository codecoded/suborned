"""Measure the space between a moving hand and the skinned costume beside it."""
import numpy as np
from motion_rig import AXES, turn


class WalkClearance:
    def __init__(self, rig):
        asset = rig.asset

        def descendants(joint):
            found = {joint}
            for child in asset.nodes[joint].get("children", []):
                found.update(descendants(child))
            return found

        arms = set.union(*(descendants(upper) for upper, _, _ in rig.arms))
        hands = [descendants(wrist) for _, _, wrist in rig.arms]
        self.parts = []
        for node in asset.nodes:
            if "skin" not in node or "mesh" not in node or node.get("name") == "CellWeapon":
                continue
            skin = asset.doc["skins"][node["skin"]]
            joints = np.asarray(skin["joints"])
            inverse = asset.array(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            for prim in asset.doc["meshes"][node["mesh"]]["primitives"]:
                attrs = prim["attributes"]
                slots = asset.array(attrs["JOINTS_0"])
                weights = asset.array(attrs["WEIGHTS_0"])
                weights = weights / np.maximum(weights.sum(1, keepdims=True), .0001)
                points = asset.array(attrs["POSITION"])
                faces = asset.array(prim["indices"]).reshape(-1, 3)
                dominant = joints[slots[np.arange(len(slots)), weights.argmax(1)]]
                body = faces[~np.isin(dominant[faces], list(arms)).any(axis=1)]
                edges = np.vstack([body[:, [0, 1]], body[:, [1, 2]], body[:, [2, 0]]])
                edges = np.unique(np.sort(edges, axis=1), axis=0)
                fingers = [np.isin(dominant, list(hand)) for hand in hands]
                local = np.einsum("nvjk,nk->nvj", inverse[slots], np.c_[points, np.ones(len(points))])
                self.parts.append((joints[slots], weights, local[:, :, :3], edges, fingers))
        # A separating horizontal axis certifies a gap for the whole hand.
        angles = np.linspace(-np.pi / 2, np.pi / 2, 25)
        self.axes = np.stack((np.cos(angles), np.sin(angles)))

    def section(self, pose):
        """Skin once for both hands, including clothes bound to the pelvis or spine."""
        parts = []
        for bones, weights, local, edges, fingers in self.parts:
            points = (np.einsum("nvij,nvj->nvi", pose.basis[bones], local * pose.size[bones])
                      + pose.xyz[bones])
            points = (points * weights[:, :, None]).sum(1)
            parts.append((points, points[edges], fingers))
        return parts

    def gap(self, parts, side, shoulder=None, angle=0.):
        hand = np.concatenate([p[mask[side]] for p, _, mask in parts])
        sign = 1. if side == 0 else -1.
        if angle:
            hand = shoulder + (hand - shoulder) @ turn(AXES[2], sign * angle).T
        # Clip costume edges to the height of the fingers and palm. Including
        # the cuts catches a hand passing through the middle of a large coat face.
        low, high = hand[:, 1].min() - .008, hand[:, 1].max() + .008
        outline = []
        for _, edges, _ in parts:
            a, b = edges[:, 0], edges[:, 1]
            for end in (a, b):
                outline.append(end[(end[:, 1] >= low) & (end[:, 1] <= high)])
            for height in (low, high):
                cuts = (a[:, 1] < height) != (b[:, 1] < height)
                start, span = a[cuts], b[cuts] - a[cuts]
                outline.append(start + span * ((height - start[:, 1]) / span[:, 1])[:, None])
        section = np.concatenate(outline)
        if not len(section):
            return np.inf
        axes = self.axes * np.array([[sign], [1.]])
        return (np.min(hand[:, [0, 2]] @ axes, axis=0)
                - np.max(section[:, [0, 2]] @ axes, axis=0)).max()

    def swing_planes(self, rig, poses):
        """Fit at bake time. Anticipate the widest part of each passing thigh."""
        angles = []
        for pose in poses:
            parts = self.section(pose)
            frame = []
            for side, (upper, _, _) in enumerate(rig.arms):
                shoulder = pose.xyz[upper]
                angle = 0.
                for _ in range(5):
                    gap = self.gap(parts, side, shoulder, angle)
                    if gap >= .024:
                        break
                    hand_drop = shoulder[1] - pose.xyz[rig.knuckles[side], 1]
                    angle += (.026 - gap) / hand_drop
                frame.append(angle)
            angles.append(frame)
        angles = np.asarray(angles)
        # A hand carves one smooth arc around the hip. Spread the required
        # room into adjacent phases, including when the walk loops.
        flank = len(poses) // 4
        relaxed = np.maximum.reduce([np.roll(angles, k, axis=0) - abs(k) * .007
                                     for k in range(-flank, flank + 1)])
        return (np.roll(relaxed, 1, axis=0) + 2. * relaxed + np.roll(relaxed, -1, axis=0)) / 4.
