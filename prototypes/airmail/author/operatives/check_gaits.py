"""Check authored shoe contact, root travel and cycle seams on the actual shipping skins."""
import numpy as np
from motion_rig import Asset
from stride import PROFILES, Rig, SPEED
from cell_motion import ROOT


def inspect(role):
    asset=Asset(ROOT/(role+".glb"),authoring=False)
    rig=Rig(asset,role)
    results={}
    for kind, clip_name in (("walk","stride_walk"),("run","run")):
        seconds=rig.period(kind)
        base=asset.pose(clip_name,0.)
        end=asset.pose(clip_name,seconds)
        seam=np.linalg.norm(base.xyz-end.xyz,axis=1).max()
        if seam>.001: raise ValueError(f"{role}/{kind} cycle seam {seam}")
        stance=rig.gait.stance if kind=="run" else .595
        shoes=[]
        for i in (0,1):
            foot=rig.legs[i][-1]
            inv=rig.idle.basis[foot].T
            rest=(rig.feet[i]-rig.idle.xyz[foot]) @ inv.T
            shoes.append(rest)
        phase_holds=[[],[]]
        clearance=[]
        for phase in np.linspace(0,1,121):
            pose=asset.pose(clip_name,phase*seconds)
            for i,shoe in enumerate(shoes):
                foot=rig.legs[i][-1]
                points=shoe@pose.basis[foot].T+pose.xyz[foot]
                clearance.append(points[:,1].min())
                t=(phase+i*.5)%1.
                # Test the central planted interval between heel contact and toe-off.
                if .26*stance<t<.60*stance:
                    world=pose.xyz[foot,2]+SPEED[kind]*seconds*phase
                    phase_holds[i].append((phase,world))
        slip=0.
        for holds in phase_holds:
            # The right contact can straddle the start/end of a periodic capture.
            for h in np.split(np.array(holds),np.where(np.diff(np.array(holds)[:,0])>.1)[0]+1):
                if len(h)>1: slip=max(slip,float(np.ptp(h[:,1])))
        if slip>.023 or min(clearance)<-.018:
            raise ValueError(f"{role}/{kind}: stance travel {slip:.3f} m, low sole {min(clearance):.3f} m")
        results[kind]={"period_s":seconds,"seam_mm":round(float(seam)*1000,2),"stance_slip_mm":round(slip*1000,1),"low_sole_mm":round(float(min(clearance))*1000,1)}
    return results


if __name__=="__main__":
    import json
    print(json.dumps({role:inspect(role) for role in PROFILES},indent=2))
