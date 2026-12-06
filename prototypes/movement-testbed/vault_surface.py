"""Register a rigid vault obstacle once along the approach and inspect both lips."""
import math
import numpy as np


def register(samples, halfwidth, halfdepth):
    # Pick the longitudinal registration on a 2 cm grid. The Scout keeps her original
    # motion. Maximise the minimum sole height across the whole width/depth of the solid.
    pitch = .02
    origin = -2.
    bottoms = np.full(220, np.inf)
    for skin in samples:
        for name in ("leftBoot", "rightBoot"):
            foot = skin[name]
            mask = abs(foot[:, 0]) <= halfwidth
            bins = np.floor((-foot[mask, 1] - origin) / pitch).astype(int)
            valid = (bins >= 0) & (bins < len(bottoms))
            np.minimum.at(bottoms, bins[valid], foot[mask, 2][valid])
    span = round(2 * halfdepth / pitch)
    candidates = []
    for start in range(len(bottoms) - span + 1):
        centre = origin + (start + span / 2) * pitch
        if abs(centre) > .96:
            continue
        region = bottoms[start:start+span]
        if np.all(np.isfinite(region)):
            candidates.append((region.min(), -abs(centre), centre))
    return max(candidates)[2] if candidates else 0.


def inspect_flat(samples, fixture, hz, tolerance, longest_contact, center_z=None):
    halfwidth, halfdepth = fixture["width"] / 2, fixture["depth"] / 2
    height = fixture["height"]
    center_z = round(register(samples, halfwidth, halfdepth), 3) if center_z is None else center_z
    contact, left_contact, lows, edges, worst = [], [], {}, {}, None
    closest = float("inf")
    for sub, skin in enumerate(samples):
        for side, plants in (("leftPalm",left_contact),("rightPalm",contact)):
            palm = skin[side]
            dx = np.maximum(0., abs(palm[:, 0]) - halfwidth)
            dz = np.maximum(0., abs(-palm[:, 1] - center_z) - halfdepth)
            gap = float(np.sqrt(dx*dx + dz*dz + (palm[:, 2] - height)**2).min())
            if side == "rightPalm":
                closest = min(closest,gap)
            plants.append(gap <= tolerance)
        for name in ("leftBoot", "rightBoot"):
            foot = skin[name]
            top = foot[(abs(foot[:, 0]) <= halfwidth) & (abs(-foot[:, 1] - center_z) <= halfdepth)]
            if not len(top):
                continue
            x, y, z = top[np.argmin(top[:, 2])]
            clearance = float(z - height)
            lows[name] = min(lows.get(name, math.inf), clearance)
            if worst is None or clearance < worst[0]:
                worst = clearance, sub / hz, name, [[x,z,-y], [x,height,-y]]
            for edge, sign in (("near", -1), ("far", 1)):
                strip = top[sign * (-top[:, 1] - center_z) >= halfdepth - .035]
                if len(strip):
                    ex,ey,ez = strip[np.argmin(strip[:,2])]
                    gap = float(ez - height)
                    if edge not in edges or gap < edges[edge]["clearanceM"]:
                        edges[edge] = {"clearanceM":gap,"time":sub/hz,"points":[[ex,ez,-ey],[ex,height,-ey]]}
    return {"centerZ":round(center_z,3), "rightPalmContactS":round(longest_contact(contact,hz),4),
            "rightPalmGapM":round(closest,4),"leftPalmContactS":round(longest_contact(left_contact,hz),4),
            "eitherPalmContactS":round(longest_contact([a or b for a,b in zip(contact,left_contact)],hz),4),
            "bootClearanceM":{k:round(v,4) for k,v in lows.items()},
            "edgeClearanceM":{k:round(v["clearanceM"],4) for k,v in edges.items()}, "edges":edges,
            "atRailS":worst[1] if worst else 0.,
            "bootCheck":{"boot":worst[2],"points":worst[3]} if worst else None}
