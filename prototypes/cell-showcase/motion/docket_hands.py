"""Fit the cast's own glove and fingertip vertices to the docket, pen and handset."""
import json
import numpy as np
from motion_rig import Asset
from .docket_topology import sleeve_loops
from .docket_sleeves import centre_arm_joints, fit_sleeves

# Existing vertices on the thumb and index pads. The left and right gloves have
# different topology and the clerk's bare hands have a different bind offset.
PADS = {
    "workers_d5": {"Right": (109, 88), "Left": (68, 35)},
    "c6": {"Right": (315, 295), "Left": (34, 73)},
}
GAPS = {"Paper": .015, "Pen": .014, "Phone": .045}


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def normals(points, triangles):
    faces = np.cross(points[triangles[:, 1]]-points[triangles[:, 0]],
                     points[triangles[:, 2]]-points[triangles[:, 0]])
    result = np.zeros_like(points)
    for i in range(3):
        np.add.at(result, triangles[:, i], faces)
    return result/np.maximum(np.linalg.norm(result, axis=1, keepdims=True), 1e-12)


def close_hand(local, influence, pads, side, model, grip):
    # Work in mirrored wrist space. Positive X is toward the thumb pad and Y
    # follows the fingers. Preserve the palm, sleeve and the thickness of the tips.
    mirror = np.array([1. if side == "Right" else -1., 1., 1.])
    points = local*mirror
    x, y, z = points.T
    thumb, index = pads
    iz = points[index, 2]
    base = -.040 if model == "workers_d5" else -.057
    thumb_side = smooth(base+.004, base+.038, x)*(1.-smooth(.124,.15,y))*(1.-smooth(iz+.006,iz+.051,z))
    thumb_weight = thumb_side*smooth(.060, .108, y)
    outer = smooth(iz+.009, iz+.085, z)
    finger_weight = (1.-thumb_side)*smooth(.089,.154,y)
    curled = {"Paper": .39, "Pen": .88, "Phone": 1.26}[grip]
    angle = -(curled + outer*.55)*smooth(.091,.155,y)
    cx, cy = x-base, y-.104
    bend = np.column_stack((base+np.cos(angle)*cx-np.sin(angle)*cy,
                            .104+np.sin(angle)*cx+np.cos(angle)*cy, z))
    bent = points + (bend-points)*finger_weight[:,None]
    # Oppose the thumb to the actual index pad. Keep the other fingers under
    # the sheet or around the receiver while the leading pair make contact.
    centre = .57*points[thumb] + .43*points[index]
    if grip == "Phone":
        centre[0] += .012
    gap = np.array([GAPS[grip]*.5, 0., 0.])
    goals = np.stack((centre+gap, centre-gap))
    weights = np.column_stack((thumb_weight, finger_weight*(1.-.48*outer)))
    adjust = np.linalg.solve(weights[list(pads)], goals-bent[list(pads)])
    result = (bent+weights@adjust)*mirror
    return local+(result-local)*influence[:,None]


def boot_contacts(asset, pos, slots, weights, skin, inverse):
    """Pick the actual heel and ball of each worker boot in the standing pose."""
    pose=asset.pose("idle",.2)
    joints=skin["joints"]
    transforms=np.repeat(np.eye(4)[None],len(joints),axis=0)
    transforms[:,:3,:3]=pose.basis[joints]*pose.size[joints,None,:]
    transforms[:,:3,3]=pose.xyz[joints]
    skinning=transforms@inverse
    world=np.einsum("nvij,nj,nv->ni",skinning[slots],np.c_[pos,np.ones(len(pos))],weights/weights.sum(1,keepdims=True))[:,:3]
    soles={}
    for side in ("Left","Right"):
        foot=asset.names[side+"Foot"]
        ids=[joints.index(j) for j in (foot,asset.names[side+"ToeBase"])]
        points=world[(weights*np.isin(slots,ids)).sum(1)>.70*weights.sum(1)]
        low=points[points[:,1]<points[:,1].min()+.023]
        pair=[]
        for quantile in (.14,.80):
            z=np.quantile(low[:,2],quantile)
            patch=low[abs(low[:,2]-z)<.032]
            index=np.argmin(patch[:,1])
            pair.append(np.round(pose.basis[foot].T@(patch[index]-pose.xyz[foot]),6).tolist())
        soles[side]=pair
    return soles


def fit_hands(directory):
    catalogue = {}
    for model, hands in PADS.items():
        asset = Asset(directory/"assets"/(model+".glb"), authoring=False)
        mesh = asset.doc["meshes"][0]
        prim = mesh["primitives"][0]
        attr = prim["attributes"]
        skin = asset.doc["skins"][0]
        sleeve_loops(asset, prim, skin)
        pos = asset.array(attr["POSITION"])
        triangles = asset.array(prim["indices"]).reshape(-1,3)
        base_normals = normals(pos,triangles)
        fit_sleeves(asset, attr, triangles, skin)
        slots, weights = asset.array(attr["JOINTS_0"]), asset.array(attr["WEIGHTS_0"])
        inverses = asset.array(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
        targets, names = [], []
        catalogue[model] = {}
        for side,pads in hands.items():
            slot = skin["joints"].index(asset.names[side+"Hand"])
            inv = inverses[slot]
            local = pos@inv[:3,:3].T+inv[:3,3]
            influence = (weights*(slots==slot)).sum(1)/weights.sum(1)
            assert min(influence[list(pads)])>.99, (model,side,"pad is not weighted to the wrist")
            def landmarks(points):
                return [np.round(p,6).tolist() for p in points[list(pads)]]
            locations = {"Open": landmarks(local)}
            if side=="Left":
                grips = ["Paper"]
            else:
                grips = ["Paper","Phone"] if model=="workers_d5" else ["Pen"]
            for grip in grips:
                closed = close_hand(local, influence, pads, side, model, grip)
                delta = np.asarray((closed-local)@np.linalg.inv(inv[:3,:3]).T, dtype=np.float32)
                normal_delta = normals(pos+delta,triangles)-base_normals
                assert np.max(np.linalg.norm(delta,axis=1))<.14
                assert abs(np.linalg.norm(closed[pads[0]]-closed[pads[1]])-GAPS[grip])<.001
                locations[grip] = landmarks(closed)
                position = asset.put(delta,"VEC3")
                asset.doc["accessors"][position].update(min=delta.min(0).tolist(),max=delta.max(0).tolist())
                targets.append({"POSITION":position, "NORMAL":asset.put(normal_delta,"VEC3")})
                names.append(side+grip)
            catalogue[model][side] = locations
        prim["targets"] = targets
        mesh.setdefault("extras",{})["targetNames"] = names
        mesh["weights"] = [0.]*len(names)
        if model=="workers_d5":
            soles=boot_contacts(asset,pos,slots,weights,skin,inverses)
            (directory/"docket"/"soles.json").write_text(json.dumps(soles))
        centre_arm_joints(asset, skin, pos, triangles, catalogue[model])
        asset.save()
    (directory/"docket"/"hands.json").write_text(json.dumps(catalogue,separators=(",",":")))
