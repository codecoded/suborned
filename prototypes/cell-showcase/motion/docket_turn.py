"""Sample the alternating support feet of an ordinary quarter-turn for the two workers."""
import hashlib
import numpy as np

SOURCE = "Standing_Turn_Left_90__3231c704.fbx"
DIGEST = "2168fa5aad1d688009c0cee6d61f27bb64edb471611deba5d4260f9a87335b8c"
JOINTS = ["Hips","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot","LeftToeBase","RightToeBase"]


def heading(across):
    return np.unwrap(np.arctan2(-across[:,2],across[:,0]))


def sample(points):
    hip_yaw=heading(points[:,1]-points[:,2])
    s,c=np.sin(hip_yaw[0]),np.cos(hip_yaw[0])
    p=(points-points[0,0])@np.array([[c,0,-s],[0,1,0],[s,0,c]]).T
    turn=(hip_yaw-hip_yaw[0])/(hip_yaw[-1]-hip_yaw[0])
    sway=p[:,0]-turn[:,None]*p[-1,0]
    columns=[turn,sway[:,0],sway[:,1],sway[:,2]]
    for ankle,toe in [(5,7),(6,8)]:
        sole=p[:,toe]-p[0,toe]
        stride=sole[-1,[0,2]]
        travel=sole[:,[0,2]]@stride/(stride@stride)
        travel=np.clip((travel-.009)/.982,0.,1.)
        lift=np.maximum(0.,sole[:,1]-.002)
        # Preserve the captured roll through the ball of the foot. Absolute toe
        # heading becomes noisy when the heel lifts nearly vertical on a swing.
        line=p[:,toe]-p[:,ankle]
        pitch=np.arctan2(-line[:,1],np.linalg.norm(line[:,[0,2]],axis=1))
        pitch=np.clip(pitch-pitch[0],-.28,.42)
        arc=sole[:,[0,2]]-travel[:,None]*stride
        swing=np.clip(lift/.018,0.,1.)
        columns.extend((travel,lift,pitch*swing,arc[:,0]*swing,arc[:,1]*swing))
    result=np.column_stack(columns)
    assert result.shape==(57,14) and turn[-1]>.99
    return np.round(result,6)


def capture(library,to_game):
    import bpy
    path=library/SOURCE
    assert hashlib.sha256(path.read_bytes()).hexdigest()==DIGEST, path
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path))
    scene=bpy.context.scene
    rig=next(o for o in scene.objects if o.type=="ARMATURE" and o.animation_data)
    bones={b.name.rsplit(":",1)[-1]:b for b in rig.pose.bones}
    world=to_game@rig.matrix_world
    first,last=map(int,rig.animation_data.action.frame_range)
    points=[]
    for frame in range(first,last+1):
        scene.frame_set(frame)
        points.append([world@bones[n].head for n in JOINTS])
    return sample(np.asarray(points))
