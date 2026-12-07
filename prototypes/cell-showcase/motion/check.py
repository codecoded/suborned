"""Check imported clip data against the stage furniture and the approved leg tracks."""
from pathlib import Path
import numpy as np

from .fit import Asset, Rig, SET, turn, Z


def verify_actions(path: Path, role: str):
    asset = Asset(path,authoring=False)
    rig = Rig(asset,role.lower())
    def length(name):
        return max(float(times[-1]) for times,_ in asset.tracks(name).values())
    def check(condition,reason):
        if not condition:
            raise ValueError(f"{role} · {reason}")
    worst_grip = 0.
    for t in np.linspace(0,1,9):
        p = asset.pose("drive",t*length("drive"))
        rotation = turn(Z,np.deg2rad(SET["steer_degrees"])*np.sin(2*np.pi*t))
        for sign,j in zip((1,-1),rig.knuckles):
            grip = np.array(SET["wheel"])+rotation @ (np.array([.94*sign,.34,0])*SET["wheel_radius"])
            worst_grip = max(worst_grip,np.linalg.norm(grip-p.xyz[j]))
        sole = min(s.vertices(p)[:,1].min() for s in rig.shoes)
        check(sole>SET["footwell"]-.018,f"boot passes below the car floor at {t:.2f} ({sole:.3f} m)")
    check(worst_grip<.023,f"hand misses the wheel by {worst_grip:.3f} m")
    for a,b in (("enter_car","drive"),("drive","exit_car"),("sit_down","seated"),
                ("seated","stand_up"),("take_cover","in_cover"),("in_cover","leave_cover"),
                ("low_enter","low_hold"),("low_hold","low_leave")):
        last,first=asset.pose(a,length(a)),asset.pose(b,0.)
        check(np.max(np.abs(last.xyz-first.xyz))<.002,f"position discontinuity between {a} and {b}")
        check(np.max(np.abs(last.rot-first.rot))<.004,f"rotation discontinuity between {a} and {b}")
    for verb,base in (("walk_fire","stride_walk_armed"),("run_fire","run_armed")):
        period=length(base)
        bones=[rig.hip,*rig.legs[0],*rig.legs[1]]
        for phase in (*SET["shot_phases"],.04,.43,.88):
            clock=phase*length(verb)
            moving=asset.pose(verb,clock)
            stride=asset.pose(base,clock%period)
            check(np.max(np.linalg.norm(moving.xyz[bones]-stride.xyz[bones],axis=1))<.016,
                  f"{verb} changes the stride at phase {phase:.2f}")
    return worst_grip
