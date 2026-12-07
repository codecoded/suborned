"""Measure exported boot skins against actual stair treads during two alternating steps."""
import numpy as np

from cell_motion import PROFILES, ROOT
from motion_rig import Asset
from stair_stride import GAITS, RISER, SECTION, TREAD, ease
from stride import Rig


def inspect(rig, clip):
    verb = clip.removesuffix("_armed")
    sign = 1. if verb=="step_up" else -1.
    profile = SECTION[verb]
    period = GAITS[rig.role][verb]
    keys = rig.asset.tracks(clip)
    assert abs(max(time[-1] for time,_ in keys.values())-period)<.0001
    phases = np.arange(120)/120.
    poses = [rig.asset.pose(clip,q*period) for q in phases]
    seam = np.linalg.norm(poses[0].xyz-rig.asset.pose(clip,period).xyz,axis=1).max()
    assert seam<.001, (clip,"loop seam",seam)
    worst_penetration, plant_gap, drift = 0.,0.,0.
    for i,shoe in enumerate(rig.shoes):
        local = np.asarray([shoe.vertices(p) for p in poses])
        f = (phases+.5*i)%1.
        swing = np.clip((f-profile["release"])/(1.-profile["release"]),0.,1.)
        z = .5+2*(ease(profile["travel"],swing)-f)
        h = profile["elevation"]
        y = .5-2*f+ease(h[:2],swing)+ease(h[2:],swing)
        for tread,rise in ((TREAD,RISER),(.291,.185),(.431,.185)):
            # The same centre-to-centre transform used by Godot's two-leg
            # solver. Test every vertex against the horizontal top under it.
            world = local.copy()
            world[:,:,2] += (phases*(2*tread)+z*(tread-TREAD))[:,None]
            world[:,:,1] += sign*(phases*(2*rise)+y*(rise-RISER))[:,None]
            tiers = np.floor(world[:,:,2]/tread)
            surface = (tiers+.5)*rise*sign
            gap = (world[:,:,1]-surface).min(axis=1)
            worst_penetration = max(worst_penetration,-gap.min())
            loaded = (f>.11)&(f<.44)
            plant_gap = max(plant_gap,abs(gap[loaded]).max())
            # A single patch of the sole must stay over one particular tread
            # through load acceptance. Contact alone can pass for a sliding boot.
            contact = world[loaded]
            start = np.argmin(contact[0,:,1])
            step = contact[:,start]
            drift = max(drift,np.linalg.norm(np.ptp(step[:,[0,2]],axis=0)))
            assert np.all(tiers[loaded,start]==i), (rig.role,clip,i,"wrong landing")
            assert gap[(f>.70)&(f<.91)].max()>.028, (rig.role,clip,i,"no swing clearance")
    print(f"{rig.role:8} {clip:16}  below tread {1000*worst_penetration:4.1f} mm  "
          f"loaded gap {1000*plant_gap:4.1f} mm  plant travel {1000*drift:4.1f} mm",flush=True)
    return worst_penetration<.012 and plant_gap<.013 and drift<.015


if __name__=="__main__":
    passed = []
    for role in PROFILES:
        rig = Rig(Asset(ROOT/(role+".glb"),authoring=False),role)
        for clip in ("step_up","step_down","step_up_armed","step_down_armed"):
            passed.append(inspect(rig,clip))
    if not all(passed):
        raise SystemExit("A stair sole failed its geometric contact check")
