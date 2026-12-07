"""Evaluate the actual weighted boot vertices without skinning the rest of the character."""
import numpy as np


class ShoeSkin:
    def __init__(self):
        self.surfaces = []
        self.toe_weights = []

    @classmethod
    def pair(cls, asset):
        pair = [cls(), cls()]
        for node in asset.nodes:
            if "skin" not in node or "mesh" not in node:
                continue
            skin = asset.doc["skins"][node["skin"]]
            joints = np.array(skin["joints"])
            inv = asset.array(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
            for prim in asset.doc["meshes"][node["mesh"]]["primitives"]:
                attrs = prim["attributes"]
                if "JOINTS_0" not in attrs:
                    continue
                slots, weights = asset.array(attrs["JOINTS_0"]), asset.array(attrs["WEIGHTS_0"])
                weights = weights/np.maximum(weights.sum(1)[:,None], .0001)
                points = asset.array(attrs["POSITION"])
                for side, shoe in zip(("Left","Right"),pair):
                    toes = [i for i,j in enumerate(joints) if asset.nodes[j].get("name","").startswith(side+"Toe")]
                    foot = [i for i,j in enumerate(joints) if asset.nodes[j].get("name","")==side+"Foot"]
                    mask = (np.isin(slots,toes+foot)*weights).sum(1) > .48
                    if mask.any():
                        shoe.surfaces.append((joints,inv,slots[mask],weights[mask],np.c_[points[mask],np.ones(sum(mask))]))
                        shoe.toe_weights.extend((np.isin(slots[mask],toes)*weights[mask]).sum(1))
        if any(len(shoe.toe_weights)<8 for shoe in pair):
            raise ValueError("Skin has no weighted boot on one side")
        return pair

    def vertices(self, pose):
        result = []
        for joints,inv,slots,weights,points in self.surfaces:
            world = np.repeat(np.eye(4)[None],len(joints),axis=0)
            world[:,:3,:3] = pose.basis[joints]*pose.size[joints,None,:]
            world[:,:3,3] = pose.xyz[joints]
            matrices = world @ inv
            result.append(np.einsum("njik,nk,nj->ni",matrices[slots],points,weights)[:,:3])
        return np.concatenate(result)
