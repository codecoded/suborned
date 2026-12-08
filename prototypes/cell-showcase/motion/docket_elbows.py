"""Find continuous elbow paths through the reachable, clear poses of each arm."""
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.ndimage import gaussian_filter1d

HERE=Path(__file__).resolve().parent
CAST=("Fixer","Kjersti","Cyril","Lukac")


def continuous_path(options):
    xyz=options[:,:,:3].astype(float)
    costs=options[:,:,3].astype(float)
    path=np.zeros(len(xyz),dtype=int)
    parent=np.zeros(costs.shape,dtype=int)
    total=costs[0].copy()
    for f in range(1,len(xyz)):
        travel=np.linalg.norm(xyz[f-1,:,None,:]-xyz[f,None,:,:],axis=2)
        # Choose over the entire gesture. Penalising travel per frame prevents
        # the elbow flipping between two individually valid IK solutions.
        steps=total[:,None]+30.*travel**2+400.*np.maximum(0.,travel-.043)**2
        parent[f]=steps.argmin(0)
        total=steps.min(0)+costs[f]
    path[-1]=total.argmin()
    for f in range(len(path)-1,0,-1):
        path[f-1]=parent[f,path[f]]
    points=gaussian_filter1d(xyz[np.arange(len(path)),path],1.15,axis=0,mode="nearest")
    return np.rint(points*1000.).astype(int).tolist()


def fit_elbows(project,engine,options_file):
    output=project/"docket/elbows.json"
    output.write_text("{}")
    subprocess.run(engine+["--script",str(HERE/"sample_elbows.gd"),"--",str(options_file)],check=True,timeout=60)
    choices=np.fromfile(options_file,dtype="<f4").reshape(-1,len(CAST),2,48,4)
    tracks={name+side:continuous_path(choices[:,i,j]) for i,name in enumerate(CAST) for j,side in enumerate(("Left","Right"))}
    output.write_text(json.dumps(tracks,separators=(",",":")))
