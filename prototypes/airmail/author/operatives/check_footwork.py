"""Measure the shoe that the player sees, including the heel block and toe box."""
from pathlib import Path

import numpy as np

from capture_cycle import INDEX, SIDES


def contact_patches(vertices):
    z = vertices[:,2]
    rear = z<np.quantile(z,.25)
    fore = z>np.quantile(z,.78)
    return [end & (vertices[:,1]<vertices[end,1].min()+.017) for end in (rear,fore)]


def shoe_motion(rig, side, poses, vertices):
    thigh,knee,ankle = rig.legs[side]
    bind = rig.asset.pose(None)
    heel,ball = contact_patches(rig.shoes[side].vertices(bind))
    sole = vertices[:,ball].mean(1)-vertices[:,heel].mean(1)
    shin = np.array([p.xyz[knee]-p.xyz[ankle] for p in poses])
    femur = np.array([p.xyz[knee]-p.xyz[thigh] for p in poses])
    cosine = (shin*sole).sum(1)/(np.linalg.norm(sole,axis=1)*np.linalg.norm(shin,axis=1))
    return dict(angle=np.rad2deg(np.arccos(np.clip(cosine,-1.,1.))),
                outsole=vertices[:,:,1].min(1),
                heel=vertices[:,heel,1].min(1), forefoot=vertices[:,ball,1].min(1),
                knee=np.array([p.xyz[knee] for p in poses]),
                thigh_pitch=np.rad2deg(np.arctan2(femur[:,2],-femur[:,1])),
                pitch=np.rad2deg(np.arctan2(sole[:,1],np.linalg.norm(sole[:,[0,2]],axis=1))),
                reach=np.array([p.xyz[ankle,2]-p.xyz[thigh,2] for p in poses]),
                extension=np.array([p.xyz[ankle,2]-p.xyz[knee,2] for p in poses]))


def check_walking_roll(role, feet):
    with np.load(Path(__file__).with_name("cmu_strides.npz")) as archive:
        recorded = archive[role+"_walk"]
    capture_phase = np.arange(len(recorded))/len(recorded)
    for side, foot in zip(SIDES, feet, strict=True):
        heel, front, sole = foot["heel"], foot["forefoot"], foot["outsole"]
        strike = np.flatnonzero((np.roll(sole,1)>.01)&(sole<=.01))
        passing = np.flatnonzero((np.roll(foot["reach"],1)<0.)&(foot["reach"]>=0.))
        assert len(strike)==len(passing)==1, (role,side,"walking contact or passing step")
        assert .025<front[strike[0]]-heel[strike[0]]<.08, (role,side,"heel-first landing")
        flat = (heel<.012)&(front<.012)
        assert flat.mean()>.16, (role,side,"weight never settles on the shoe")
        # Distinguish a heel rolling over a planted forefoot from a rigid shoe
        # tipping down only after the entire foot is already in the air.
        heel_rise = heel-front
        rolling = (front<.012)&(heel_rise>.035)
        assert rolling.mean()>.10 and heel_rise[rolling].max()>.11, (role,side,"missing push-off")
        assert sole[passing[0]]>.015 and .025<sole.max()<.10, (role,side,"swing clearance")
        ray = recorded[:,INDEX[side+"ToeBase"]]-recorded[:,INDEX[side+"Foot"]]
        pitch = np.degrees(np.arctan2(ray[:,1],np.hypot(ray[:,0],ray[:,2])))
        phase = np.arange(len(sole))/len(sole)
        reference = np.interp(phase,capture_phase,pitch,period=1.)
        reference -= np.median(reference[flat])
        rms = np.sqrt(np.mean((foot["pitch"]-reference)**2))
        assert rms<10., (role,side,"boot lost the performer's ankle roll",rms)


def check_stride(role, kind, feet):
    if kind=="run":
        for f in feet:
            forward = f["reach"]>=0.
            # A tucked rear heel is part of a running stride. Carrying that
            # height under the leading knee turns the run into a high-step drill.
            assert f["thigh_pitch"].max()<55., (role,"high leading knee",f["thigh_pitch"].max())
            assert f["outsole"][forward].max()<.15, (role,"high leading boot")
        half = len(feet[0]["angle"])//2
        def mismatch(key):
            return np.abs(feet[0][key]-np.roll(feet[1][key],half)).max()
        angle = min(f["angle"][f["outsole"]>.10].min() for f in feet)
        assert angle>65., (role,"folded running ankle",angle)
        assert mismatch("angle")<9., (role,"uneven ankle recovery",mismatch("angle"))
        assert mismatch("reach")<.035 and mismatch("outsole")<.030, (role,"unbalanced running steps")
        across = feet[0]["knee"]-feet[1]["knee"]
        passing = np.linalg.norm(across[:,[1,2]],axis=1)<.14
        assert np.all(across[passing,0]>.12), (role,"knees cross during recovery")
    elif role in ("scout","tech"):
        reach = max(f["reach"].max() for f in feet)
        shin = max(f["extension"].max() for f in feet)
        assert reach<.35 and shin<.11, (role,"walking foot extends ahead of the knee",reach,shin)
        check_walking_roll(role,feet)
    elif role=="fixer":
        for f in feet:
            assert f["pitch"].min()>-45. and f["pitch"].max()<14., ("shoe over-rotates",f["pitch"])
            assert .04<f["outsole"].max()<.09, ("swing clears the other shoe",f["outsole"].max())


def check_walking_carriage(rig, poses, armed=False):
    neck = rig.asset.names["Neck"]
    side_lean, head_offset = [], []
    for p in poses:
        shoulders = .5*(p.xyz[rig.arms[0][0]]+p.xyz[rig.arms[1][0]])
        trunk = shoulders-p.xyz[rig.hip]
        head = p.xyz[rig.head]-p.xyz[neck]
        lean = np.degrees(np.arctan2(trunk[2], trunk[1]))
        low, high = (2., 6.5) if armed else (4., 11.)
        assert low < lean < high, (rig.role, "walking chest over belt", lean)
        assert abs(np.degrees(np.arctan2(head[2],head[1])))<16., (rig.role,"neck lean")
        assert abs(p.xyz[rig.head,2]-shoulders[2])<.075, (rig.role,"head ahead of shoulders")
        hips = .5*(p.xyz[rig.legs[0][0]] + p.xyz[rig.legs[1][0]])
        axis = shoulders - hips
        side_lean.append(np.degrees(np.arctan2(axis[0], axis[1])))
        head_offset.append(p.xyz[rig.head, 0] - hips[0])
    if not armed:
        assert min(side_lean) < 0. < max(side_lean) and abs(np.mean(side_lean)) < 1.5, (
            rig.role, "chest stays over one leg")
        assert abs(np.mean(head_offset)) < .015 and np.max(np.abs(head_offset)) < .04, (
            rig.role, "head carried to one side")


def check_fixer_heels(rig):
    asset, bind = rig.asset,rig.asset.pose(None)
    standing = {"idle","open_door","watch","listen","talk","hit","pass_item","persuade"}
    for side,skin in enumerate(rig.shoes):
        ankle = rig.legs[side][-1]
        rest = skin.vertices(bind)
        heel,ball = contact_patches(rest)
        local = (rest[heel]-bind.xyz[ankle]) @ bind.basis[ankle]/bind.size[ankle]
        for clip in asset.clips:
            length = max(t[-1] for t,_ in asset.tracks(clip).values())
            for at in np.linspace(0.,length,9):
                p = asset.pose(clip,at)
                boot = skin.vertices(p)
                rigid = (local*p.size[ankle]) @ p.basis[ankle].T + p.xyz[ankle]
                error = np.linalg.norm(boot[heel]-rigid,axis=1).max()
                assert error<.001, (side,clip,"heel block flexes",error)
                if clip in standing:
                    y = [boot[patch,1].min() for patch in (heel,ball)]
                    assert min(y)>-.003 and max(y)<.013, (side,clip,"unplanted heel or ball",y)
