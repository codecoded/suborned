"""Verify weight transfer, knee recovery, contact and phase on the exported playable skins."""
import numpy as np

from captured_stride import PERIOD, stride_speed
from cell_motion import ROOT
from motion_rig import AXES, Asset, unit
from stride import Rig

SAMPLES = 120


def leg_metrics(rig, poses, side, speed, seconds):
    thigh, knee, ankle = rig.legs[side]
    rest = (rig.feet[side]-rig.idle.xyz[ankle]) @ rig.idle.basis[ankle]
    flat = rig.feet[side]
    ball = rest[(flat[:, 2]>np.quantile(flat[:, 2], .65)) & (flat[:, 1]<np.quantile(flat[:, 1], .38))].mean(axis=0)
    floor, contact_point, bend = [], [], []
    for p in poses:
        floor.append((rest @ p.basis[ankle].T+p.xyz[ankle])[:, 1].min())
        contact_point.append(p.basis[ankle] @ ball+p.xyz[ankle])
        upper = p.xyz[knee]-p.xyz[thigh]
        lower = p.xyz[ankle]-p.xyz[knee]
        cosine = np.dot(upper, lower)/(np.linalg.norm(upper)*np.linalg.norm(lower))
        bend.append(np.degrees(np.arccos(np.clip(cosine, -1., 1.))))
    sole = np.asarray(floor)
    # A continuous eighth of a stride carrying weight on the same part of the shoe.
    # World coordinates include the actor's actual navigation displacement.
    world = np.tile(np.asarray(contact_point)[:, [0, 2]], (2, 1))
    world[:, 1] += np.arange(len(world))*speed*seconds/len(poses)
    low = np.tile(sole, 2)
    duration = len(poses)//8
    slip = min((np.linalg.norm(np.ptp(world[i:i+duration], axis=0)) for i in range(len(poses))
                if low[i:i+duration].max()<.017), default=np.inf)
    return sole, max(bend), slip, np.median(np.array(bend)[sole<.012])


def upper_body(rig, poses):
    wrist_bend, palm_roll, swing, tilt, finger_bends = [], [], [], [], []
    for pose in poses:
        centre = .5*(pose.xyz[rig.arms[0][0]]+pose.xyz[rig.arms[1][0]])-pose.xyz[rig.hip]
        tilt.append(np.degrees(np.arctan2(centre[2],centre[1])))
    for side, (shoulder, elbow, wrist) in zip(("Left","Right"),rig.arms):
        joints = rig.asset.names
        index = joints.get(side+"IndexProximal",joints.get(side+"HandIndex1"))
        little = joints.get(side+"LittleProximal",joints.get(side+"HandPinky1"))
        middle = [joints.get(side+"Middle"+part,joints.get(side+"HandMiddle"+str(i+1)))
                  for i,part in enumerate(("Proximal","Intermediate","Distal"))]
        hand_z = []
        for pose in poses:
            knuckles = pose.xyz[[index,little]]
            axis = unit(knuckles.mean(axis=0)-pose.xyz[wrist])
            thumb_edge = knuckles[0]-knuckles[1]
            thumb_edge = unit(thumb_edge-axis*np.dot(thumb_edge,axis))
            forearm = unit(pose.xyz[wrist]-pose.xyz[elbow])
            wrist_bend.append(np.degrees(np.arccos(np.clip(np.dot(axis,forearm),-1.,1.))))
            palm_roll.append(np.degrees(np.arccos(np.clip(np.dot(thumb_edge,unit(np.cross(axis,AXES[0]))),-1.,1.))))
            first,second,end=pose.xyz[middle]
            flex=np.dot(unit(second-first),unit(end-second))
            finger_bends.append(np.degrees(np.arccos(np.clip(flex,-1.,1.))))
            hand_z.append(pose.xyz[wrist,2]-pose.xyz[shoulder,2])
        swing.append(np.ptp(hand_z))
    return dict(trunk_pitch_deg=round(np.mean(tilt),1), wrist_bend_deg=round(max(wrist_bend),1),
                palm_roll_deg=round(max(palm_roll),1), hand_swing_cm=round(100.*min(swing),1),
                finger_flex_deg=round(np.median(finger_bends),1))


def inspect(role):
    asset = Asset(ROOT/(role+".glb"), authoring=False)
    rig = Rig(asset, role)
    results = {}
    for kind, clip in (("walk", "stride_walk"), ("run", "run")):
        seconds = max(times[-1] for times, _ in asset.tracks(clip).values())
        assert abs(seconds-PERIOD[role][kind]) < .0001
        phases = np.arange(SAMPLES)/SAMPLES
        poses = [asset.pose(clip, seconds*q) for q in phases]
        end = asset.pose(clip, seconds)
        seam = np.max(np.linalg.norm(poses[0].xyz-end.xyz, axis=1))
        legs = [leg_metrics(rig, poses, i, stride_speed(role, kind), seconds) for i in (0, 1)]
        soles = np.stack([leg[0] for leg in legs])
        flight = np.mean(soles.min(axis=0)>.016)
        bend = min(leg[1] for leg in legs)
        slip = max(leg[2] for leg in legs)
        correlations = []
        for (hip, _, ankle), (shoulder, _, hand) in zip(rig.legs, rig.arms):
            foot_z = [p.xyz[ankle, 2]-p.xyz[hip, 2] for p in poses]
            wrist_z = [p.xyz[hand, 2]-p.xyz[shoulder, 2] for p in poses]
            correlations.append(np.corrcoef(foot_z, wrist_z)[0, 1])
        armed_error, grip_error = 0., 0.
        left,right=(arm[-1] for arm in rig.arms)
        grip=rig.aim.basis[right].T @ (rig.aim.xyz[left]-rig.aim.xyz[right])
        for j in range(0, SAMPLES, 5):
            armed = asset.pose(clip+"_armed", seconds*phases[j])
            grip_error=max(grip_error,np.linalg.norm(armed.basis[right].T @ (armed.xyz[left]-armed.xyz[right])-grip))
            for chain in rig.legs:
                armed_error = max(armed_error, np.linalg.norm(armed.xyz[list(chain)]-poses[j].xyz[list(chain)], axis=1).max())
        crown = [p.xyz[rig.hip, 1] for p in poses]
        # Catch a knee flipping near extension, including across the loop boundary.
        knee_peaks = []
        for _, knee, _ in rig.legs:
            path = np.array([p.xyz[knee] for p in poses])
            knee_peaks.append(np.max(np.linalg.norm(np.roll(path, -1, axis=0)-path, axis=1))*SAMPLES/seconds)
        values = dict(seam_mm=round(seam*1000, 2), sole_low_mm=round(soles.min()*1000, 1),
                      plant_drift_mm=round(slip*1000, 1), knee_flex_deg=round(bend),
                      flight_pct=round(flight*100), arm_leg_correlation=round(max(correlations), 2),
                      equipped_leg_delta_mm=round(armed_error*1000, 1), grip_error_mm=round(grip_error*1000,1),
                      hip_travel_cm=round(np.ptp(crown)*100, 1),
                      peak_knee_speed_mps=round(max(knee_peaks), 2))
        values.update(upper_body(rig,poses))
        supported_knee=max(leg[3] for leg in legs)
        values["support_knee_deg"]=round(supported_knee,1)
        results[kind] = values
        valid = (seam<.001 and soles.min()>-.016 and slip<.034 and armed_error<.004 and grip_error<.002
                 and max(correlations)<-.40 and max(knee_peaks)<6.6
                 and 0.<values["trunk_pitch_deg"]<23. and values["wrist_bend_deg"]<19.
                 and values["palm_roll_deg"]<26. and values["hand_swing_cm"]>22. and 16.<values["finger_flex_deg"]<62.
                 and ((kind=="walk" and flight<.025 and bend>42. and supported_knee<34. and np.ptp(crown)<.095)
                      or (kind=="run" and .04<flight<.60 and bend>68.)))
        if not valid:
            raise ValueError(f"{role} {kind}: {values}")
    return results


if __name__ == "__main__":
    import json
    print(json.dumps({role:inspect(role) for role in PERIOD}, indent=2))
