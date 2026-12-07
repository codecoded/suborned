"""Tailor the knee and upper shin of the v158 trousers on the final indexed mesh."""
import numpy as np
from scipy.interpolate import PchipInterpolator


# Heights in metres from the knee pivot. Each row describes the change in
# half-width, change in depth (both fractions), and forward offset in metres.
# The shin gets volume on both sides; the shallow forward bias shapes the patella.
SECTIONS = np.array([
    [-.225, 0.,    0.,    0.],
    [-.185, .012,  .014,  0.],
    [-.145, .052,  .053,  .001],
    [-.100, .120,  .125,  .0025],
    [-.060, .178,  .182,  .0035],
    [-.035, .185,  .177,  .0045],
    [ .000, .144,  .135,  .0060],
    [ .035, .118,  .089,  .0045],
    [ .075, .080,  .046,  .0025],
    [ .125, .023,  .016,  .0005],
    [ .170, 0.,    0.,    0.],
])


def fit_trousers(asset):
    mesh = next(m for m in asset.doc["meshes"] if m.get("name") == "Fixer uniform and protected face")
    if mesh.get("extras", {}).get("trouserKneeFit") == 1:
        return
    node = next(n for n in asset.nodes if "mesh" in n and asset.doc["meshes"][n["mesh"]] is mesh)
    skin = asset.doc["skins"][node["skin"]]
    joint_names = [asset.nodes[j]["name"] for j in skin["joints"]]
    inverse_bind = asset.array(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    bind_centres = np.linalg.inv(inverse_bind)[:, :3, 3]
    attributes = mesh["primitives"][0]["attributes"]
    positions = asset.array_view(attributes["POSITION"])
    normals = asset.array_view(attributes["NORMAL"])
    slots = asset.array(attributes["JOINTS_0"])
    weights = asset.array(attributes["WEIGHTS_0"])
    profile = PchipInterpolator(SECTIONS[:, 0], SECTIONS[:, 1:], axis=0)
    slope = profile.derivative()

    for side in ("Left", "Right"):
        thigh, shin = (joint_names.index(side + bone) for bone in ("UpperLeg", "LowerLeg"))
        knee = bind_centres[shin]
        height = positions[:, 1] - knee[1]
        leg_weight = (weights * ((slots == thigh) | (slots == shin))).sum(axis=1)
        region = (leg_weight > .5) & (height > SECTIONS[0, 0]) & (height < SECTIONS[-1, 0])
        y = height[region].astype(float)
        width, depth, forward = profile(y).T
        dw, dd, df = slope(y).T
        # The centre of the cloth sits slightly behind the pivot. Keep both legs'
        # authored asymmetry and let the original skin weights carry the new cut.
        x = positions[region, 0] - knee[0]
        z = positions[region, 2] - (knee[2] - .020)
        positions[region, 0] += x * width
        positions[region, 2] += z * depth + forward

        # Inverse-transpose of this warp. UV seams keep their authored normals.
        n = normals[region].astype(float)
        n[:, 0] /= 1. + width
        n[:, 2] /= 1. + depth
        n[:, 1] -= x * dw * n[:, 0] + (z * dd + df) * n[:, 2]
        normals[region] = n / np.linalg.norm(n, axis=1)[:, None]

    mesh.setdefault("extras", {})["trouserKneeFit"] = 1
