"""Bake the cell's gait and interaction library onto its final game rigs. Run with numpy and scipy."""
import argparse
from pathlib import Path

import numpy as np
from motion_rig import Asset, AXES, turn, unit
from stride import PROFILES, Rig, TAU
from captured_stride import CapturedStride
from capture_cycle import TAKES
from fixer_walk import FixerStairApproach
from mixamo_walk import MixamoWalk
from fixer_knees import fit_trousers
from fixer_boot import fit_boots, fit_standing_pose
from fixer_holster import bake_holster
from stair_stride import StairStride

X, Y, Z = AXES
ROOT = Path(__file__).resolve().parents[2]/"game"/"assets"


def envelope(t):
    t = np.clip(t,0.,1.)
    return t*t*(3.-2.*t)


def gesture(rig, kind, t):
    idle = rig.idle
    p = idle.clone()
    chest, head = rig.chest,rig.head
    loops = kind in ("watch","listen","talk","work_panel","receiver")
    # Loops meet at the exact same pose. One-shots end back in the neutral stance.
    beat = np.sin(TAU*t)
    reach = 1. if loops else envelope(t/.36)*(1.-envelope((t-.66)/.34))
    if kind == "hit":
        force = envelope(t/.16)*(1.-envelope((t-.16)/.84))
        p.orient(chest,turn(X,-.26*force)@turn(Z,.11*force)@p.basis[chest])
        p.orient(head,turn(X,.14*force)@p.basis[head])
        return p
    facing = {"watch": .1+.17*beat, "listen": -.36+.035*beat, "talk":.055*beat}
    p.orient(chest,turn(X,(.065 if kind!="take_charge" else -.08)*reach)@p.basis[chest])
    p.orient(head,turn(Y,facing.get(kind,0.)*reach)@turn(Z,(.12 if kind=="listen" else 0.)*reach)@p.basis[head])
    if kind=="receiver": p.orient(head,turn(X,.31) @ p.basis[head])
    # Targets are metres from the shoulder, in game space, with elbow poles outboard.
    for i, chain in enumerate(rig.arms):
        a,b,c = chain
        sign = 1 if i==0 else -1
        if kind in ("watch","listen","open_door","talk","pass_item","persuade") and i==0:
            continue
        if kind == "open_door":
            offset = [-.035,-.32,.305+.12*envelope((t-.32)/.31)]
        elif kind == "watch":
            offset = [-.022,.115,.17]
        elif kind == "listen":
            # An unarmed observer inclines their head; the hand stays off the ear.
            offset = [-.055,-.41,.13]
        elif kind == "talk":
            offset = [-.075,-.29+.045*beat,.22+.055*beat]
        elif kind == "receiver":
            offset = [sign*-.09,-.22+.014*beat,.25]
        elif kind == "pass_item":
            offset = [-.01,-.29,.39]
        elif kind == "persuade":
            offset = [-.12,-.21+.055*beat,.30]
        elif kind == "take_charge":
            offset = [sign*.14,-.17,.34]
        else:  # cabinet service
            offset = [sign*.05,-.17+.045*np.sin(TAU*t+1.8*i),.34+.035*np.cos(TAU*t+2.2*i)]
        target = (1.-reach)*p.xyz[c]+reach*(p.xyz[a]+np.array(offset))
        p.limb(chain,target,sign*.65*X-Z-.12*Y)
        axis=unit(p.xyz[c]-p.xyz[b])-.12*Y
        if kind=="open_door": axis=.86*Y+.50*Z
        elif kind=="watch": axis=.90*X+.18*Z
        elif kind=="receiver": axis=.82*Z-sign*.46*X+.10*Y
        elif kind=="work_panel": axis=.84*Z+.30*Y
        rig.hand(p,i,axis,reach)
    return p


def bake(path, role, *, walk_only=False):
    asset = Asset(path)
    if walk_only:
        previous = Asset(path, authoring=False)
        baked = previous.doc["animations"][asset.base["animations"]:]
        if not {"stride_walk", "stride_walk_armed"} <= {clip["name"] for clip in baked}:
            raise ValueError(f"{path} needs a full motion bake before updating individual walks")
    if role == "fixer":
        fit_trousers(asset)
        fit_boots(asset)
        fit_standing_pose(asset)
        if not walk_only:
            bake_holster(asset)
    if walk_only:
        # Keep earlier actions, including Fixer's holster, in their full-bake
        # order so updating her walk also preserves animation indices.
        first_walk = next(i for i, clip in enumerate(baked) if clip["name"] in ("stride_walk", "stride_walk_armed"))
        for clip in baked[:first_walk]:
            asset.copy_baked_animation(previous, clip)
        baked = baked[first_walk:]
    rig = Rig(asset,role)
    walk_credit = "Adobe Mixamo Standard Walk, original Fixer v158 take" if role == "fixer" else "Adobe Mixamo Standard Walk, c9ccc2e9"
    credit = asset.doc["asset"].setdefault("extras", {}).setdefault("locomotionCredit", {})
    credit.update({
        "source": "Carnegie Mellon University Graphics Lab Motion Capture Database, NSF EIA-0196217",
        "bvhConversion": "Bruce Hahne", "walk": walk_credit,
        "run": TAKES[role+"_run"], "stairs": "CMU 113_20, separate ascent and descent transfers",
    })
    if not walk_only:
        # Stair approach poses were authored at these cadences on the measured flights.
        if role == "fixer":
            stair_walk = FixerStairApproach(rig)
        else:
            stair_walk = CapturedStride(rig, "walk", period={"scout": .91, "tech": .97, "enforcer": 1.03}[role])
    kinds = ("walk",) if walk_only else ("walk","run","step_up","step_down")
    for kind in kinds:
        if kind == "walk" and role == "fixer":
            # Both street actions play the take already rigged for this costume.
            # Share its original samplers, including the timing and ponytail keys.
            for source in ("walk", "walk_armed"):
                asset.doc["animations"].append({**asset.clips[source], "name": "stride_" + source})
            continue
        if kind=="walk":
            take = MixamoWalk(rig)
        elif kind=="run":
            take = CapturedStride(rig,"run")
        else:
            take = StairStride(rig, kind, stair_walk)
        period = take.period
        samples = getattr(take,"key_phases",np.linspace(0.,1.,round(period*30)+1))
        for armed in (False, True):
            poses = [take.pose(phase,armed) for phase in samples]
            name = ("stride_walk" if kind=="walk" else kind)+("_armed" if armed else "")
            asset.animation(name,poses,samples*period)
    if walk_only:
        # Stair poses take their upper body from the walk. Re-solving them can
        # also twist a planted calf, even when the foot target is identical.
        # Carry the approved samples into the compacted buffer verbatim.
        for clip in baked:
            if clip["name"] not in ("stride_walk", "stride_walk_armed"):
                asset.copy_baked_animation(previous, clip)
        asset.save()
        return
    gestures = {"open_door": .84, "watch": 2.6, "listen": 2.15, "talk": 1.48,"hit": .34, "pass_item": .85}
    if role=="tech": gestures["work_panel"] = 1.7
    if role=="enforcer": gestures["take_charge"] = .95
    if role=="fixer": gestures["persuade"] = 1.15
    if role=="scout": gestures["receiver"] = 1.50
    for name, duration in gestures.items():
        samples = np.linspace(0.,1.,round(duration*22)+1)
        asset.animation(name,[gesture(rig,name,t) for t in samples],samples*duration)
    asset.save()
    print(role, len(asset.doc["animations"]), path.stat().st_size, flush=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets",type=Path,default=ROOT)
    parser.add_argument("--walk-only",action="store_true",help="Update level walking on a previously baked rig.")
    parser.add_argument("--roles",nargs="+",choices=list(PROFILES),default=list(PROFILES))
    args=parser.parse_args()
    for role in args.roles:
        bake(args.assets/(role+".glb"),role,walk_only=args.walk_only)
