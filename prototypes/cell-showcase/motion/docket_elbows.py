"""Bake coupled elbow and palm paths in chest space from the actual Godot poses."""
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

HERE=Path(__file__).resolve().parent
CAST=("Fixer","Kjersti","Cyril","Lukac")
ELBOW_ANGLES=np.arange(32)*2*np.pi/32
GRIP_ANGLES=np.deg2rad(np.arange(-165,181,15))

def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)

def dot(a,b):
    return (a*b).sum(axis=-1,keepdims=True)

def slide(v,axis):
    return v-axis*dot(v,axis)

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

def swing(v,target):
    """Minimum rotation taking one unit direction to another."""
    return Rotation.from_quat(unit(np.concatenate([np.cross(v,target),1.+dot(v,target)],axis=-1)))

def radii(y,slim):
    if slim: return np.full_like(y,.201),np.full_like(y,.152)
    hip=.018*(1.-smooth(.91,1.15,y))
    return .263+hip,.225+hip

def clear_wrist(w,sign,slim):
    x,y,z=w.T
    mid=-.017 if slim else .008
    rx,rz=radii(y,slim)
    rx=rx+.023
    rz=rz+.022
    v=z-mid
    inside=((x/rx)**2+(v/rz)**2<1.)&(y<=1.48)
    outward=sign*x>.085
    c=w.copy()
    c[:,0]=np.where(inside&outward,sign*rx*np.sqrt(np.maximum(0.,1.-(v/rz)**2)),x)
    c[:,2]=np.where(inside&~outward,mid+rz*np.sqrt(np.maximum(0.,1.-(x/rx)**2)),z)
    return c

def gap(v,margin,slim):
    x,y,z=v.T
    rx,rz=radii(y,slim)
    rx=rx+margin
    rz=rz+margin
    z=z-(-.017 if slim else .008)
    return np.where(y>1.49,.15,(np.hypot(x/rx,z/rz)-1.)*np.minimum(rx,rz))

def sheet_gap(v,row):
    point=Rotation.from_quat(row[43:47]).apply(v)+row[40:43]
    outside=abs(point)-[.166,.0075,.118]
    return np.linalg.norm(np.maximum(outside,0.),axis=1)+np.minimum(outside.max(1),0.)

def grip_grid(cylinder):
    axial=np.deg2rad(np.arange(-180,180,30)) if cylinder else np.zeros(1)
    inclinations=np.zeros(1) if cylinder else np.deg2rad([-22.,0.,22.])
    return np.stack(np.meshgrid(GRIP_ANGLES,axial,inclinations),axis=-1).reshape(-1,3)

def palm_choices(home,goal,amount,shaft,angles):
    if amount<=1e-5: return Rotation.from_quat([home.as_quat()]),np.zeros(1)
    # The pinch can approach an edge at several bearings. Once both fingers
    # close, the whole hand keeps a single orientation in the prop's frame.
    az,roll,tilt=angles.T
    radial=Rotation.from_rotvec(roll[:,None]*unit(shaft))
    tangent=Rotation.from_rotvec(np.column_stack([az,az*0,az*0]))
    incline=Rotation.from_rotvec(np.column_stack([tilt*0,tilt*0,tilt]))
    final=radial*goal*tangent*incline
    delta=(final*home.inv()).as_rotvec()
    return Rotation.from_rotvec(delta*amount)*home, amount*(.012*az**2+.009*roll**2+.12*tilt**2)

def candidates(row,sign,slim,angles,grip_scores=False):
    root,old_elbow,old_wrist,home_wrist=row[:12].reshape(4,3)
    home=Rotation.from_quat(row[12:16])
    neutral=Rotation.from_quat(row[16:20])
    hand_axis=row[20:23]
    contact=row[23:26]
    facing=Rotation.from_quat(row[26:30])
    anchor,approach=row[30:36].reshape(2,3)
    amount=row[36]
    palm,grip_cost=palm_choices(home,facing,amount,row[37:40],angles)
    travel=np.sin(np.pi*amount)
    target=(home_wrist+home.apply(anchor))*(1.-amount)+contact*amount+approach*travel
    wrists=target-palm.apply(anchor)
    wrists+=travel*(clear_wrist(wrists,sign,slim)-wrists)
    axis=unit(wrists-root)
    a=np.linalg.norm(old_elbow-root)
    b=np.linalg.norm(old_wrist-old_elbow)
    distance=np.linalg.norm(wrists-root,axis=1)
    actual=np.clip(distance,abs(a-b)+.001,a+b-.001)
    wrist=root+axis*actual[:,None]
    reach_error=abs(distance-actual)
    along=(a*a-b*b+actual**2)/(2.*actual)
    centre=root+axis*along[:,None]
    radius=np.sqrt(np.maximum(0.,a*a-along**2))
    prior=unit(slide(old_elbow-root,axis))
    out=unit(slide(np.array([.60*sign,-1.,-.28]),axis))
    pole=unit((1.-amount)*prior+amount*out)
    spoke=pole[:,None,:]*np.cos(ELBOW_ANGLES)[None,:,None]+np.cross(axis,pole)[:,None,:]*np.sin(ELBOW_ANGLES)[None,:,None]
    es=centre[:,None,:]+radius[:,None,None]*spoke
    count=len(ELBOW_ANGLES)
    e=es.reshape(-1,3)
    w=np.repeat(wrist,count,axis=0)
    up=unit(e-root)
    fore=unit(w-e)
    initial=unit(old_elbow-root)
    upper_rotation=swing(np.broadcast_to(initial,up.shape),up)
    next_axis=upper_rotation.apply(unit(old_wrist-old_elbow))
    after=swing(next_axis,fore)*upper_rotation*neutral
    orientations=np.repeat(palm.as_quat(),count,axis=0)
    hand=Rotation.from_quat(orientations)
    local_axis=hand.inv().apply(fore)
    bend=np.arccos(np.clip(local_axis@hand_axis,-1.,1.))
    delta=(hand*after.inv()).as_quat()
    roll=2.*np.arctan2(dot(delta[:,:3],fore)[:,0],delta[:,3])
    roll=(roll+np.pi)%(2.*np.pi)-np.pi
    # A pinched file should read as an extension of the forearm. Penalise both
    # sideways wrist kinks and placing the whole pronation load on a cuff.
    loss=.60*bend**2+12.*np.maximum(0.,bend-.38)**2
    loss+=.12*roll**2+10.*np.maximum(0.,abs(roll)-1.48)**2
    loss+=np.repeat(grip_cost+2600.*reach_error**2,count)
    loss+=.72*np.linalg.norm(es-(centre+pole*radius[:,None])[:,None,:],axis=-1).ravel()**2
    free=gap(root+.64*(e-root),.018,slim)
    for point,margin in [(e,.044),(.60*e+.40*w,.046),(.25*e+.75*w,.044)]:
        free=np.minimum(free,gap(point,margin,slim))
    loss+=9300.*np.maximum(0.,.017-free)**2
    loss+=210.*np.maximum(0.,e[:,1]-root[1]+.095)**2
    for point in (w+.057*hand.apply([0.,1.,0.]),w+hand.apply([0.,.102,-.025])):
        loss+=12000.*np.maximum(0.,.011-gap(point,.039,slim))**2
    if amount==0.:
        # A free arm keeps its captured swing, including the Fixer's gesture.
        # Displace its elbow only when the sleeve needs room beside the coat.
        loss=.23*np.linalg.norm(es-(centre+prior*radius[:,None])[:,None,:],axis=-1).ravel()**2
        loss+=2400.*np.maximum(0.,.012-free)**2
    if row[47]>.5:
        paper=sheet_gap(e,row)
        for f in (.25,.5,.75,.91):
            paper=np.minimum(paper,sheet_gap(e+f*(w-e),row))
        loss+=150.*amount*np.maximum(0.,.058-paper)**2
    if grip_scores: return loss.reshape(len(palm),count).min(1)
    if not np.isfinite(loss).all(): raise ValueError("Invalid grip candidate")
    # Keep several elbow directions per grip so the path can avoid a flip well
    # before the minimum for an individual frame changes sides.
    if len(palm)>1:
        block=loss.reshape(len(palm),8,-1)
        best=block.argmin(2)+np.arange(8)*block.shape[2]+np.arange(len(palm))[:,None]*count
        best=best.ravel()
        best=best[np.argsort(loss[best],kind='stable')[:84]]
    else: best=np.arange(len(e))
    return e[best],orientations[best],roll[best],loss[best]

def continuous_path(rows,side,slim):
    previous=None
    states=[]
    sign=-1. if side=="Right" else 1.
    grids={1:grip_grid(False),2:grip_grid(True),3:grip_grid(True)}
    sockets={}
    for prop,grid in grids.items():
        held=rows[(rows[:,49]==prop)&(rows[:,48]>.998)]
        if not len(held): continue
        # Choose a grip that fits the entire lift and transfer. Optimising one
        # pose at a time lets a closed palm rotate around stationary fingertips.
        sample=held[np.linspace(0,len(held)-1,min(20,len(held)),dtype=int)]
        def best(options):
            scores=np.stack([candidates(row,sign,slim,options,True) for row in sample])
            return options[(scores.mean(0)+.70*scores.max(0)).argmin()]
        socket=best(grid)
        step=np.array([15.,0.,12.]) if prop==1 else np.array([15.,30.,0.])
        offsets=np.stack(np.meshgrid([-1.,0,1.],[-1.,0,1.],[-1.,0,1.]),axis=-1).reshape(-1,3)
        for scale in (.5,.22):
            fine=socket+np.deg2rad(step*scale)*offsets
            fine[:,2]=np.clip(fine[:,2],-.40,.40)
            socket=best(np.unique(fine,axis=0))
        sockets[prop]=socket
    for row in rows:
        prop=int(row[49])
        grip=grids[prop] if prop else np.zeros((1,3))
        if prop in sockets and row[48]>0:
            socket=sockets[prop]
            if row[48]>=.998: grip=socket[None,:]
            else:
                offset=(grip-socket+np.pi)%(2*np.pi)-np.pi
                grip=socket+(1.-smooth(0.,.998,row[48]))*offset
        e,q,twist,cost=candidates(row,sign,slim,grip)
        parent=None
        if previous is not None:
            old_e,old_q,old_twist,old_cost=previous
            move=np.linalg.norm(old_e[:,None,:]-e[None,:,:],axis=2)
            # q and -q represent the same hand. Penalise angular travel and
            # abrupt forearm roll even when the fingertips would stay in place.
            turn=2.*np.arccos(np.clip(abs(old_q@q.T),0.,1.))
            axial=abs(old_twist[:,None]-twist[None,:])
            costs=old_cost[:,None]+38.*move**2+6.*turn**2+1.7*axial**2
            costs+=450.*np.maximum(0.,move-.047)**2+45.*np.maximum(0.,turn-.13)**2
            parent=costs.argmin(0)
            cost=cost+costs.min(0)
        states.append((e,q,parent))
        previous=e,q,twist,cost-cost.min()
    pick=previous[3].argmin()
    elbows=[];hands=[]
    for e,q,parent in reversed(states):
        elbows.append(e[pick]);hands.append(q[pick])
        if parent is not None: pick=parent[pick]
    e=np.array(elbows[::-1]); q=np.array(hands[::-1])
    for f in range(1,len(q)):
        if np.dot(q[f],q[f-1])<0: q[f]*=-1
    e=gaussian_filter1d(e,1.6,axis=0,mode="nearest")
    q=unit(gaussian_filter1d(q,1.7,axis=0,mode="nearest"))
    # Filtering in chest space should never loosen a closed hand on a turning
    # prop. Ease back onto the selected socket as the fingers make contact.
    for f,row in enumerate(rows):
        blend=smooth(.82,.998,row[48])
        if not blend: continue
        target,_=palm_choices(Rotation.from_quat(row[12:16]),Rotation.from_quat(row[26:30]),
                              row[36],row[37:40],sockets[int(row[49])][None,:])
        old=Rotation.from_quat(q[f])
        offset=(target[0]*old.inv()).as_rotvec()
        q[f]=(Rotation.from_rotvec(blend*offset)*old).as_quat()
    return np.rint(np.column_stack([e*1000.,q*32767.])).astype(int).tolist()

def fit_elbows(project,engine,options_file):
    output=project/"docket/elbows.json"
    output.write_text("{}")
    subprocess.run(engine+["--script",str(HERE/"sample_elbows.gd"),"--",str(options_file)],check=True,timeout=60)
    inputs=np.fromfile(options_file,dtype="<f4").reshape(-1,len(CAST),2,50).astype(float)
    tracks={name+side:continuous_path(inputs[:,i,j],side,name=="Fixer") for i,name in enumerate(CAST) for j,side in enumerate(("Left","Right"))}
    output.write_text(json.dumps(tracks,separators=(",",":")))
