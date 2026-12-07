"""Extract the load-bearing transfers on CMU 113_20's staircase, in actor space."""
import argparse
import hashlib
from pathlib import Path

import numpy as np
from scipy.interpolate import CubicSpline

from capture_cycle import INDEX, JOINTS, normalize_heading, read_bvh

# Right foot landing on the middle tread to the next left foot contact. The
# performer crosses a two-riser platform, allowing both directions facing forward.
TAKE = "113_20"
SOURCE_SHA256 = "27a003b2ae15f089a284b205b4dcc2aec9ad0e889f21882e8dc3b3c282acd370"
FRAMES = {"step_up": (252, 336), "step_down": (429, 505)}
MIRROR = np.array([INDEX[n.replace("Left", "Right") if n.startswith("Left") else
                         n.replace("Right", "Left") if n.startswith("Right") else
                         {"LThumbEnd": "RThumbEnd", "RThumbEnd": "LThumbEnd"}.get(n, n)] for n in JOINTS])


def extract(points, first, last):
    margin = 12
    window = normalize_heading(points[first-margin:last+margin+1])
    left, right = INDEX["LeftFoot"], INDEX["RightFoot"]
    span = last-first
    times = np.arange(-margin, span+margin+1)/span
    root, end = window[margin, 0], window[margin+span, 0]
    drift = root+(end-root)*times[:, None]
    drift[:, 0] = (window[margin,right,0]+window[span+margin,left,0])*.5
    curve = CubicSpline(times, window-drift[:,None])
    cycle = []
    for q in np.arange(64)/32.:
        # Mirror the other half-step and blend through each contact using
        # neighbouring recorded frames. Both sides share the same weight transfer.
        half = int(np.floor(q+.5))
        u = q-half
        def take(n, time):
            pose = curve(time)
            return pose[MIRROR]*[-1.,1.,1.] if n%2==0 else pose
        width = .10
        if abs(u)<width:
            weight = .5+.5*np.sin(.5*np.pi*u/width)
            frame = (1.-weight)*take(half-1,u+1.)+weight*take(half,u)
        elif u<0.:
            frame = take(half-1,u+1.)
        else:
            frame = take(half,u)
        cycle.append(frame)
    return np.asarray(cycle,dtype='<f4')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bvh", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if hashlib.sha256(args.bvh.read_bytes()).hexdigest() != SOURCE_SHA256:
        raise ValueError("Expected the pinned CMU 113_20 BVH")
    points, dt = read_bvh(args.bvh)
    if abs(dt-1/120.)>.00001:
        raise ValueError("Expected the 120 Hz CMU conversion")
    np.savez_compressed(args.output, **{kind:extract(points,*frames) for kind,frames in FRAMES.items()})
