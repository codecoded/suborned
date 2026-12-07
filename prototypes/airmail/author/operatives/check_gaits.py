"""Verify weight transfer, knee recovery, contact and phase on the exported playable skins."""
from pathlib import Path

import numpy as np

from captured_stride import PERIOD, stride_speed
from cell_motion import ROOT
from check_footwork import check_fixer_heels, check_stride, shoe_motion
from motion_rig import AXES, Asset, unit
from stride import Rig
from walk_clearance import WalkClearance
from fixer_catwalk import cycle

SAMPLES = 120


def check_fixer_trousers(asset):
    """Compare the actual cloth below each knee with its own upper calf."""
    node = next(n for n in asset.nodes if "mesh" in n and
                asset.doc["meshes"][n["mesh"]].get("name") == "Fixer uniform and protected face")
    skin = asset.doc["skins"][node["skin"]]
    inverse_bind = asset.array(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    pivots = np.linalg.inv(inverse_bind)[:, :3, 3]
    primitive = asset.doc["meshes"][node["mesh"]]["primitives"][0]
    vertices = asset.array(primitive["attributes"]["POSITION"])
    faces = asset.array(primitive["indices"]).reshape(-1, 3)
    edges = np.concatenate((faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]))
    for side in ("Left", "Right"):
        knee_index = skin["joints"].index(asset.names[side + "LowerLeg"])
        knee = pivots[knee_index]
        spans = []
        for below in (.135, .060, .040):
            height = vertices[:, 1] - (knee[1] - below)
            ends = height[edges]
            a, b = edges[(ends[:, 0] >= 0) != (ends[:, 1] >= 0)].T
            fraction = height[a] / (height[a] - height[b])
            cut = vertices[a] + fraction[:, None] * (vertices[b] - vertices[a])
            # At these heights each leg is a separate island in the bind pose.
            ring = cut[np.abs(cut[:, 0] - knee[0]) < .095]
            spans.append(np.ptp(ring[:, [0, 2]], axis=0))
        ratio = np.asarray(spans[1:]) / spans[0]
        assert np.all((ratio >= .92) & (ratio <= 1.06)), (side, "upper shin to calf", ratio)


def leg_metrics(rig, poses, side, speed, seconds):
    thigh, knee, ankle = rig.legs[side]
    flat = rig.feet[side]
    forefoot = ((flat[:,2]>np.quantile(flat[:,2],.65)) & (flat[:,1]<np.quantile(flat[:,1],.38)))
    vertices = np.asarray([rig.shoes[side].vertices(pose) for pose in poses])
    sole = vertices[:,:,1].min(axis=1)
    contact_point = vertices[:,forefoot].mean(axis=1)
    # Evaluate the vertex patches that actually bear on the floor, including
    # toes. Compare the same vertices at consecutive times in world space.
    next_vertices = np.roll(vertices,-1,axis=0)
    y = .5*(vertices[:,:,1]+next_vertices[:,:,1])
    pressure = np.exp(-(y-y.min(axis=1)[:,None])/.002)
    pressure /= pressure.sum(axis=1)[:,None]
    step = (next_vertices-vertices)[:,:,[0,2]]
    step[:,:,1] += speed*seconds/len(poses)
    displacement = np.linalg.norm((pressure[:,:,None]*step).sum(axis=1),axis=1)
    contact_slip = displacement[y.min(axis=1)<.014].sum()
    bend = []
    for p in poses:
        upper = p.xyz[knee]-p.xyz[thigh]
        lower = p.xyz[ankle]-p.xyz[knee]
        cosine = np.dot(upper, lower)/(np.linalg.norm(upper)*np.linalg.norm(lower))
        bend.append(np.degrees(np.arccos(np.clip(cosine, -1., 1.))))
    # A continuous eighth of a stride carrying weight on the same part of the shoe.
    # World coordinates include the actor's actual navigation displacement.
    world = np.tile(np.asarray(contact_point)[:, [0, 2]], (2, 1))
    world[:, 1] += np.arange(len(world))*speed*seconds/len(poses)
    low = np.tile(sole, 2)
    duration = len(poses)//8
    slip = min((np.linalg.norm(np.ptp(world[i:i+duration], axis=0)) for i in range(len(poses))
                if low[i:i+duration].max()<.017), default=np.inf)
    return (sole, max(bend), slip, np.median(np.array(bend)[sole<.012]), contact_slip, min(bend),
            np.asarray(bend), shoe_motion(rig,side,poses,vertices))


def upper_body(rig, poses):
    wrist_bend, palm_roll, swing, tilt, finger_bends = [], [], [], [], []
    head_lead = []
    for pose in poses:
        shoulders = .5*(pose.xyz[rig.arms[0][0]]+pose.xyz[rig.arms[1][0]])
        head_lead.append(pose.xyz[rig.head,2]-shoulders[2])
        centre = shoulders-pose.xyz[rig.hip]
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
    return dict(trunk_pitch_deg=round(np.mean(tilt),1), head_lead_cm=round(100.*max(head_lead),1),
                head_rise_cm=round(100.*np.ptp([p.xyz[rig.head,1] for p in poses]),1),
                wrist_bend_deg=round(max(wrist_bend),1),
                palm_roll_deg=round(max(palm_roll),1), hand_swing_cm=round(100.*min(swing),1),
                finger_flex_deg=round(np.median(finger_bends),1))


def heel_tracks(rig, poses):
    boots = [np.array([shoe.vertices(p) for p in poses]) for shoe in rig.shoes]
    left, right = boots
    # Test the whole boot when the toe of either shoe is alongside the other.
    # Runway heel prints can be closer together when one boot is far ahead.
    overlap = ((left[:,:,2].min(1)<=right[:,:,2].max(1)) &
               (right[:,:,2].min(1)<=left[:,:,2].max(1)))
    clearance = (left[:,:,0].min(1)-right[:,:,0].max(1))[overlap].min()
    prints = []
    for boot in boots:
        heel = boot[:,:,2] < boot[:,:,2].min(1)[:,None]+.25*np.ptp(boot[:,:,2],axis=1)[:,None]
        prints.append(np.median(boot[:,:,0][heel & (boot[:,:,1]<.012)]))
    return prints[0]-prints[1], clearance


def heel_strikes(sole):
    return np.flatnonzero((sole<=.01) & (np.roll(sole,1)>.01))


def fixer_walk_phrasing(rig, poses):
    joints = np.stack([p.xyz for p in poses])
    fitted = np.stack([joints[:,c[0][0]] - joints[:,c[1][0]] for c in (rig.legs, rig.arms)], axis=1)
    # Compare to landmarks on the actual FBX. Its shoulders anticipate the
    # change of direction in her hips. A generic sinusoid can pass a range test.
    with np.load(Path(__file__).with_name("fixer_catwalk_take.npz")) as take:
        source = cycle(take["across"])(np.arange(len(poses))/len(poses))
    raw, street = [np.arctan2(v[:,:,2], v[:,:,0]) for v in (source, fitted)]
    offsets = range(-len(poses)//8, len(poses)//8+1)
    def match(k, column):
        return np.corrcoef(np.roll(raw[:,column],k), street[:,column])[0,1]
    shift = max(offsets, key=lambda k: match(k,0))
    fidelity = min(match(shift,j) for j in (0,1))
    roll = [np.ptp(np.arctan2(v[:,0,1], v[:,0,0])) for v in (source,fitted)]
    assert fidelity > .94 and .50 < roll[1]/roll[0] < .78, ("Catwalk Walk transfer", fidelity, roll)
    recoil = np.ptp(joints[:, rig.hip, 2])
    minimum_elbow_bends = []
    for arm, elbow, wrist in rig.arms:
        upper, lower = joints[:,elbow]-joints[:,arm], joints[:,wrist]-joints[:,elbow]
        cosine = (upper * lower).sum(1) / (np.linalg.norm(upper, axis=1) * np.linalg.norm(lower, axis=1))
        minimum_elbow_bends.append(np.degrees(np.arccos(np.clip(cosine.max(), -1., 1.))))
    assert .010 < recoil < .05, ("Fixer walking weight transfer", recoil)
    assert min(minimum_elbow_bends) > 10., ("Fixer locks her elbows", minimum_elbow_bends)
    return dict(catwalk_turn_correlation=round(fidelity,3), source_hip_roll_deg=round(np.degrees(roll[0]),1),
                fitted_hip_roll_deg=round(np.degrees(roll[1]),1), hip_fore_aft_cm=round(recoil*100,1),
                minimum_elbow_bend_deg=round(min(minimum_elbow_bends),1))


def check_glove_gap(rig, poses):
    clearance = WalkClearance(rig)
    gap = min(clearance.gap(section, side) for section in map(clearance.section, poses) for side in (0, 1))
    assert gap > .008, (rig.role, "glove intersects uniform", gap)
    return round(1000*gap, 1)


def heel_loading(sole, bend):
    # A heel accepts the body's weight, then its knee straightens as the
    # pelvis travels over the shoe. Measure both events from actual contact.
    strikes = heel_strikes(sole)
    if len(strikes)!=1:
        return 0.
    age = ((np.arange(len(sole))-strikes[0]) % len(sole))/len(sole)
    return bend[(age>=.055)&(age<=.20)].max()-bend[(age>=.25)&(age<=.40)].min()


def step_balance(legs, pelvis_height, seconds):
    left, right = legs
    count = len(pelvis_height)
    half = count//2
    # Compare at the same point in alternating steps, including the approach
    # to toe-off. Identical peak bends alone can hide a late push from one leg.
    knee_gap = np.max(abs(left[6]-np.roll(right[6],half)))
    sole_gap = np.max(abs(left[0]-np.roll(right[0],half)))
    hip_gap = np.max(abs(pelvis_height-np.roll(pelvis_height,half)))
    strikes = [heel_strikes(leg[0]) for leg in legs]
    beat_error = seconds
    if all(len(hit)==1 for hit in strikes):
        interval = (strikes[1][0]-strikes[0][0]) % count
        beat_error = seconds*abs(interval/count-.5)
    return knee_gap, sole_gap, hip_gap, beat_error


def tail_motion_retained(asset, clip):
    # Quaternion signs are interchangeable. Compare the full angular range
    # of each authored ponytail joint, independent of the clip's start phase.
    def excursion(quaternions):
        unit_q = quaternions/np.linalg.norm(quaternions,axis=1,keepdims=True)
        dots = np.einsum("ij,kj->ik",unit_q,unit_q)
        return np.arccos(np.clip(np.min(abs(dots)),0.,1.))
    ratios = []
    for strand in range(2):
        for joint in range(5):
            key = (asset.names[f"HairTail_{strand}_{joint}"],"rotation")
            ratios.append(excursion(asset.tracks(clip)[key][1])/excursion(asset.tracks("walk")[key][1]))
    return min(ratios)


def check_mixamo_walk(rig, seconds, phases, poses):
    asset = rig.asset
    source_seconds = max(t[-1] for t, _ in asset.tracks("walk").values())
    assert abs(source_seconds - 35/30) < .0001
    assert "Mixamo" in asset.doc["asset"]["extras"]["locomotionCredit"]["walk"]
    raw = [asset.pose("walk", (q * source_seconds + 8/30) % source_seconds) for q in phases]
    source_hip = np.array([p.xyz[rig.hip] for p in raw])
    assert np.ptp(source_hip[:, 0]) > .03 and np.ptp(source_hip[:, 1]) > .04, "capture lost its hip travel"
    fitted = {arm[0] for arm in rig.arms}
    if rig.role != "scout":
        fitted.update(j for chain in rig.legs for j in chain)
        fitted.update((rig.spine, asset.names["Neck"], rig.head))
    captured = [j for j in asset.joints if j not in fitted]
    feet_and_gaze = [chain[-1] for chain in rig.legs] + [rig.head]
    def angular_error(actual, expected):
        delta = actual @ expected.transpose(0, 2, 1)
        return np.degrees(np.arccos(np.clip((np.trace(delta, axis1=1, axis2=2)-1.)/2., -1., 1.)))
    local_error, world_error = [], []
    for p, original in zip(poses, raw, strict=True):
        local_error.extend(angular_error(p.rot[captured], original.rot[captured]))
        # The foot keeps the take's roll, pitch and toe articulation through
        # heel strike and push-off, even when the passing knee needs more room.
        world_error.extend(angular_error(p.basis[feet_and_gaze], original.basis[feet_and_gaze]))
    largest = max(local_error)
    assert largest < .15 and max(world_error) < .32, (rig.role, "lost capture", largest, max(world_error))
    for thigh, knee, ankle in rig.legs:
        def flexion(sequence):
            upper = np.array([unit(p.xyz[knee]-p.xyz[thigh]) for p in sequence])
            lower = np.array([unit(p.xyz[ankle]-p.xyz[knee]) for p in sequence])
            return np.arccos(np.clip((upper*lower).sum(1), -1., 1.))
        bend, donor = flexion(poses), flexion(raw)
        assert np.corrcoef(bend, donor)[0, 1] > .88 and np.max(abs(bend-donor)) < np.radians(26.), (
            rig.role, "passing knee lost the captured timing or shape")
    end = asset.pose("stride_walk", seconds)
    assert np.max(np.linalg.norm(end.xyz - poses[0].xyz, axis=1)) < .0001
    shift = np.array([p.xyz[rig.hip] for p in poses]) - source_hip
    assert np.max(np.linalg.norm(shift, axis=1)) < (.03 if rig.role == "scout" else .045)
    both_soles = []
    drifts = []
    for side, shoe in enumerate(rig.shoes):
        vertices = np.array([shoe.vertices(p) for p in poses])
        sole = vertices[:, :, 1].min(1)
        both_soles.append(sole)
        assert -.003 < sole.min() and .05 < sole.max() < .15
        next_frame = np.roll(vertices, -1, axis=0)
        height = (vertices[:, :, 1] + next_frame[:, :, 1]) / 2
        pressure = np.exp(-(height - height.min(1)[:, None])/.002)
        pressure /= pressure.sum(1)[:, None]
        travel = ((next_frame-vertices)*pressure[:, :, None]).sum(1)[:, [0, 2]]
        travel[:, 1] += stride_speed(rig.role, "walk") * seconds / len(poses)
        # A toe passing just above the stone is airborne. Measure the
        # load-bearing frames and require a continuous midstance on each foot.
        loaded = height.min(1) < .003
        assert loaded.mean() > .30
        span = len(loaded) // 6
        assert np.convolve(np.tile(loaded, 2).astype(int), np.ones(span, int), "valid").max() == span
        drift = np.linalg.norm(travel[loaded], axis=1).sum()
        assert drift < .045, (rig.role, "loaded boot skates", side, drift)
        drifts.append(float(drift))
    assert np.max(np.min(both_soles, axis=0)) < .004
    left, right = (chain[-1] for chain in rig.arms)
    grip = rig.aim.basis[right].T @ (rig.aim.xyz[left]-rig.aim.xyz[right])
    legs = [j for chain in rig.legs for j in chain] + [asset.names.get(s+"Toes", asset.names.get(s+"ToeBase")) for s in ("Left", "Right")]
    for q, p in zip(phases, poses, strict=True):
        ready = asset.pose("stride_walk_armed", q*seconds)
        assert np.allclose(ready.xyz[legs], p.xyz[legs], atol=.0001)
        assert np.allclose(ready.basis[legs], p.basis[legs], atol=.0001)
        held = ready.basis[right].T @ (ready.xyz[left]-ready.xyz[right])
        assert np.linalg.norm(grip-held) < .002
    upper = upper_body(rig, poses)
    assert -.5 < upper["trunk_pitch_deg"] < 9. and upper["head_lead_cm"] < 8.5, (rig.role, upper)
    if rig.role == "enforcer":
        assert 0. < upper["head_lead_cm"] < 7. and upper["head_rise_cm"] < 5.5, (rig.role, upper)
    print_width, _ = heel_tracks(rig, poses)
    return dict(source="Mixamo Standard Walk", period_s=round(float(seconds), 3), **upper,
                heel_print_width_cm=round(100*print_width, 1),
                max_source_angle_deg=round(float(largest), 3), glove_gap_mm=check_glove_gap(rig, poses),
                max_root_fit_mm=round(1000*np.linalg.norm(shift, axis=1).max(), 1),
                loaded_boot_drift_cm=[round(100*x, 1) for x in drifts])


def inspect(role):
    asset = Asset(ROOT/(role+".glb"), authoring=False)
    if role == "fixer":
        check_fixer_trousers(asset)
    rig = Rig(asset, role)
    if role=="fixer":
        check_fixer_heels(rig)
    results = {}
    for kind, clip in (("walk", "stride_walk"), ("run", "run")):
        seconds = max(times[-1] for times, _ in asset.tracks(clip).values())
        assert abs(seconds-PERIOD[role][kind]) < .0001
        phases = np.arange(SAMPLES)/SAMPLES
        poses = [asset.pose(clip, seconds*q) for q in phases]
        if role != "fixer" and kind == "walk":
            results[kind] = check_mixamo_walk(rig, seconds, phases, poses)
            continue
        end = asset.pose(clip, seconds)
        seam = np.max(np.linalg.norm(poses[0].xyz-end.xyz, axis=1))
        legs = [leg_metrics(rig, poses, i, stride_speed(role, kind), seconds) for i in (0, 1)]
        check_stride(role,kind,[leg[7] for leg in legs])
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
            for side,chain in zip(("Left","Right"),rig.legs):
                toe = asset.names.get(side+"Toes",asset.names.get(side+"ToeBase"))
                for joint in (chain[-1],toe):
                    turn_error = armed.basis[joint] @ poses[j].basis[joint].T
                    angle = np.arccos(np.clip(.5*(np.trace(turn_error)-1.),-1.,1.))
                    assert angle<np.deg2rad(3.), (role,clip,side,"equipped shoe twist",np.rad2deg(angle))
        crown = [p.xyz[rig.hip, 1] for p in poses]
        # Catch a knee flipping near extension, including across the loop boundary.
        knee_peaks = []
        for _, knee, _ in rig.legs:
            path = np.array([p.xyz[knee] for p in poses])
            knee_peaks.append(np.max(np.linalg.norm(np.roll(path, -1, axis=0)-path, axis=1))*SAMPLES/seconds)
        values = dict(period_s=round(float(seconds),3), seam_mm=round(seam*1000, 2), sole_low_mm=round(soles.min()*1000, 1),
                      plant_drift_mm=round(slip*1000, 1), knee_flex_deg=round(bend),
                      flight_pct=round(flight*100), arm_leg_correlation=round(max(correlations), 2),
                      equipped_leg_delta_mm=round(armed_error*1000, 1), grip_error_mm=round(grip_error*1000,1),
                      hip_travel_cm=round(np.ptp(crown)*100, 1),
                      peak_knee_speed_mps=round(max(knee_peaks), 2))
        values.update(upper_body(rig,poses))
        supported_knee=max(leg[3] for leg in legs)
        values["support_knee_deg"]=round(supported_knee,1)
        separation = min(p.xyz[rig.legs[0][2],0]-p.xyz[rig.legs[1][2],0] for p in poses)
        contact_slip = max(leg[4] for leg in legs)
        knee_min = min(leg[5] for leg in legs)
        values.update(ankle_separation_cm=round(100*separation,1),
                      whole_contact_drift_cm=round(100*contact_slip,1),minimum_knee_deg=round(knee_min,1))
        results[kind] = values
        valid = (seam<.001 and soles.min()>-.016 and slip<.034 and armed_error<.004 and grip_error<.002
                 and max(correlations)<-.40 and max(knee_peaks)<6.6
                 and 0.<values["trunk_pitch_deg"]<23. and values["wrist_bend_deg"]<19.
                 and values["palm_roll_deg"]<26. and values["hand_swing_cm"]>22. and 16.<values["finger_flex_deg"]<62.
                 and ((kind=="walk" and flight<.025 and bend>42. and supported_knee<34. and np.ptp(crown)<.095)
                      or (kind=="run" and .04<flight<.60 and bend>68. and np.ptp(crown)<.14)))
        if kind=="walk" or role in ("fixer","tech"):
            if kind=="walk" and role=="fixer":
                print_width, passing_gap = heel_tracks(rig,poses)
                values["glove_gap_mm"] = check_glove_gap(rig, poses)
                values.update(heel_print_width_cm=round(100*print_width,1),passing_gap_cm=round(100*passing_gap,1))
                load = min(heel_loading(leg[0],leg[6]) for leg in legs)
                tail = min(tail_motion_retained(asset,name) for name in (clip,clip+"_armed"))
                knees, soles_gap, hips, beat = step_balance(legs,np.asarray(crown),seconds)
                values.update(alternating_knee_gap_deg=round(knees,1),alternating_sole_gap_mm=round(1000*soles_gap,1),
                              alternating_hip_gap_mm=round(1000*hips,1),heel_beat_error_ms=round(1000*beat,1))
                values.update(loading_response_deg=round(load,1),source_tail_motion_pct=round(100*tail))
                valid = valid and knees<6. and soles_gap<.010 and hips<.010 and beat<.025
                valid = valid and load>6. and tail>.96 and values["hand_swing_cm"]>30.
                valid = valid and .02<print_width<.075 and passing_gap>.004 and separation>0.
            else:
                valid = valid and separation>.065
            valid = valid and contact_slip<.045 and knee_min>6.
        if kind=="walk":
            left, right = (arm[0] for arm in rig.arms)
            line = np.array([p.xyz[left]-p.xyz[right] for p in poses])
            turn = np.degrees(np.arctan2(line[:,2],line[:,0]))
            feet = [p.xyz[rig.legs[0][-1],2]-p.xyz[rig.legs[1][-1],2] for p in poses]
            timing = np.corrcoef(turn,feet)[0,1]
            values.update(shoulder_turn_deg=round(np.ptp(turn),1),shoulder_foot_correlation=round(timing,2))
            valid = valid and (16. if role=="fixer" else 9.)<np.ptp(turn)<25. and timing<-.70
            if role=="fixer":
                hip_sway, head_sway = np.ptp([p.xyz[[rig.hip,rig.head],0] for p in poses],axis=0)
                valid = valid and .045<hip_sway<.08 and head_sway<.82*hip_sway
                values.update(fixer_walk_phrasing(rig, poses))
        if kind=="walk" and role=="fixer":
            reach = max(p.xyz[ankle,2]-p.xyz[thigh,2] for p in poses for thigh,_,ankle in rig.legs)
            values["leading_ankle_cm"] = round(100*reach,1)
            valid = valid and reach<.35 and values["head_lead_cm"]<7. and values["head_rise_cm"]<5.5 and supported_knee<27.
        if not valid:
            raise ValueError(f"{role} {kind}: {values}")
    return results


def check_cell(results):
    walks = {role: clips["walk"] for role, clips in results.items()}
    scout, fixer, tech, enforcer = (walks[r] for r in ("scout", "fixer", "tech", "enforcer"))
    assert tech["period_s"] < fixer["period_s"] < scout["period_s"] < enforcer["period_s"]
    assert tech["hand_swing_cm"] + 2. < scout["hand_swing_cm"]
    middle = [walk["heel_print_width_cm"] for walk in (tech, scout)]
    assert fixer["heel_print_width_cm"] + 4. < min(middle)
    assert max(middle) + 2. < enforcer["heel_print_width_cm"]


if __name__ == "__main__":
    import json
    results = {role:inspect(role) for role in PERIOD}
    check_cell(results)
    print(json.dumps(results, indent=2))
