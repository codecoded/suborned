"""Fit a recorded stair transfer to one tread per step on each playable skin."""
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d

from capture_cycle import INDEX, SIDES
from captured_stride import CONFIG, GAITS
from fixer_walk import cycle
from ground_stride import smooth, support_plane
from motion_rig import AXES, align, turn, unit
from street_walk import pitch_segment, rolling_contact

X, Y, Z = AXES
SECTION = CONFIG["stairs"]
TREAD, RISER = SECTION["tread"], SECTION["riser"]
HALF_WIDTH = {"scout":.085, "fixer":.069, "tech":.100, "enforcer":.141}


def ease(window, swing):
    return smooth((swing-window[0])/(window[1]-window[0]))


class StairShoe:
    def __init__(self, rig, side, kind, phases):
        ascending = kind=="step_up"
        sign = 1. if ascending else -1.
        f = (phases+.5*side)%1.
        profile = SECTION[kind]
        release = profile["release"]
        swing = np.clip((f-release)/(1.-release),0.,1.)
        progress = ease(profile["travel"],swing)
        rise = profile["elevation"]
        height = .5*(ease(rise[:2],swing)+ease(rise[2:],swing))
        idle = rig.idle
        ankle = rig.legs[side][-1]
        prefix = SIDES[side]
        self.toe = rig.asset.names.get(prefix+"Toes",rig.asset.names.get(prefix+"ToeBase"))
        offsets = rig.feet[side]-idle.xyz[ankle]
        flat = support_plane(offsets)
        neutral = offsets @ flat.T
        pivot = flat @ (idle.xyz[self.toe]-idle.xyz[ankle])
        toe_weight = np.asarray(rig.shoes[side].toe_weights)[:,None]
        # On descent present the ball of the shoe to the lower tread and then
        # settle the heel. On ascent the boot flattens before the leg pushes off.
        keys = [0.,.095,.29,.44,release,.69,.78,.90,1.]
        degrees = ([1.,0.,0.,6.,25.,27.,7.,-5.,1.] if ascending else
                   [18.,1.,0.,4.,18.,30.,27.,20.,18.])
        tilt = np.deg2rad(PchipInterpolator(keys,degrees)(f))
        yaw = (-1. if side else 1.)*np.deg2rad(4. if rig.role=="enforcer" else 2.)
        hinge = -np.maximum(0.,tilt-.05)*(.37 if rig.role=="fixer" else .67)*(1.-smooth((f-release)/.14))
        self.pitch = cycle(np.rad2deg(tilt))
        self.hinge = cycle(hinge)
        self.yaw = turn(Y,yaw)
        self.base = flat @ idle.basis[ankle]
        self.toe_base = flat @ idle.basis[self.toe]
        vertices = []
        for angle,toe in zip(tilt,hinge):
            flex = neutral + toe_weight*((neutral-pivot) @ (turn(X,toe)-np.eye(3)).T)
            vertices.append(flex @ (self.yaw @ turn(X,angle)).T)
        vertices = np.array(vertices)
        roll = rolling_contact(vertices,f,progress)
        planted = int(np.argmin(abs(f-.25)))
        roll -= roll[planted]
        low = neutral[neutral[:,1]<neutral[:,1].min()+.115]
        mid = .5*(low[:,2].min()+low[:,2].max())
        # Large boots can overhang the free nosing on the narrowest gallery.
        # Leave the other end of the shoe clear of the uphill riser.
        support = f<=release
        bearing_z = vertices[support,:,2]+roll[support,None,2]
        if ascending:
            mid=max(mid,bearing_z.max()-.122)
        else:
            mid=min(mid,bearing_z.min()+.108)
        forward = roll[:,2]-mid
        sole = vertices[:,:,1].min(1)
        clear = (.060 if ascending else .043)*np.sin(np.pi*swing)**1.48
        # At each keyed pose sweep the actual soles over the lips of the
        # reference steps and the steepest/narrowest flight. Ease the required
        # clearance *before* the lip; no runtime mesh queries are necessary.
        needed = np.zeros(len(f))
        for depth,rise in ((TREAD,RISER),(.291,.185),(.431,.185)):
            world_z = (depth*(.5+2.*progress)+forward)[:,None]+vertices[:,:,2]
            obstacle = sign*rise*(np.floor(world_z/depth)-2.*height[:,None])
            needed = np.maximum(needed,(obstacle-vertices[:,:,1]+sole[:,None]).max(1))
        margin = np.sin(np.pi*swing)**.9
        needed = np.maximum(0.,needed+.012*margin)
        anticipate = np.maximum.reduce([np.roll(needed,j)-.0035*abs(j) for j in range(-52,53)])
        free = smooth(swing/.19)*smooth((1.-swing)/.17)
        clearance = np.maximum(clear,anticipate*free)
        shoe_x = (-1. if side else 1.)*(HALF_WIDTH[rig.role]+.015*np.sin(np.pi*swing)**2)
        track = np.column_stack((shoe_x+roll[:,0], .002-sole+clearance+sign*RISER*(.5-2.*f+2.*height),
                                 TREAD*(.5+2.*(progress-f))+forward))
        self.track = cycle(track)
        # Loading overlaps across double support; the outgoing leg releases
        # the pelvis as the new supporting knee starts to extend or yield.
        self.load = smooth((f+.012)/.09)*(1.-smooth((f-.50)/.10))


class StairStride:
    def __init__(self, rig, kind, walk):
        self.rig,self.kind,self.walk = rig,kind,walk
        self.period = GAITS[rig.role][kind]
        self.key_phases = np.linspace(0.,1.,49)
        with np.load(Path(__file__).with_name("cmu_stairs.npz")) as source:
            recorded = source[kind].astype(float)
        self.capture = cycle(recorded)
        phase = np.arange(128)/128.
        sample = self.capture(phase)
        self.feet = [StairShoe(rig,i,kind,phase) for i in range(2)]
        hip = rig.hip
        root = sample[:,INDEX["Hips"]].copy()
        root[:,0] = np.clip(root[:,0]*.88,-.043,.043)
        root[:,2] -= root[:,2].mean()
        root[:,2] = np.clip(root[:,2]*.5,-.025,.025)
        height, caps = [], []
        for i,side in enumerate(SIDES):
            a,b,c = rig.legs[i]
            upper,lower = np.linalg.norm(rig.idle.xyz[[b,c]]-rig.idle.xyz[[a,b]],axis=1)
            ta,kn,ft = (sample[:,INDEX[side+n]] for n in ("UpLeg","Leg","Foot"))
            v,w = kn-ta,ft-kn
            cosine = (v*w).sum(1)/(np.linalg.norm(v,axis=1)*np.linalg.norm(w,axis=1))
            foot = self.feet[i].track(phase)
            hip_offset = rig.idle.xyz[a]-rig.idle.xyz[hip]
            dx = root[:,0]+hip_offset[0]-foot[:,0]
            dz = root[:,2]+hip_offset[2]-foot[:,2]
            def hip_y(reach2):
                return foot[:,1]-hip_offset[1]+np.sqrt(np.maximum(.005,reach2-dx**2-dz**2))
            height.append(hip_y(upper**2+lower**2+2.*upper*lower*np.clip(cosine,-1.,.986)))
            caps.append(hip_y(((upper+lower)*.984)**2))
        weights = np.array([foot.load for foot in self.feet])
        y = gaussian_filter1d(np.average(height,axis=0,weights=weights),2.4,mode="wrap")
        excess = np.maximum(0.,y-np.min(caps,axis=0))
        root[:,1] = y-np.maximum.reduce([np.roll(excess,j)-.0018*abs(j) for j in range(-14,15)])
        self.root = cycle(root)

    def pose(self, phase, armed):
        rig = self.rig
        q = phase%1.
        p = self.walk.pose(q,armed)
        at = self.capture(q)
        world_head = p.basis[rig.head].copy()
        p.move(rig.hip,self.root(q)-p.xyz[rig.hip])
        # Keep each role's shoulder rhythm, grip, fingers and hair. Fit the
        # trunk over the loaded leg using the recorded stair inclination.
        axis = at[INDEX["Neck"]]-at[INDEX["Hips"]]
        pitch = np.arctan2(axis[2],axis[1])
        torso_pitch = np.clip(pitch,.06,.24) if self.kind=="step_up" else np.clip(pitch,-.025,.085)
        neck = rig.asset.names["Neck"]
        pitch_segment(p,rig.spine,rig.chest,torso_pitch)
        pitch_segment(p,rig.chest,neck,.65*torso_pitch)
        p.orient(rig.head,turn(X,.05 if self.kind=="step_up" else .10) @ world_head)
        for i,side in enumerate(SIDES):
            a,b,c = rig.legs[i]
            ray = unit(at[INDEX[side+"Foot"]]-at[INDEX[side+"UpLeg"]])
            thigh = at[INDEX[side+"Leg"]]-at[INDEX[side+"UpLeg"]]
            pole = thigh-ray*np.dot(thigh,ray)
            foot = self.feet[i]
            p.limb((a,b,c),foot.track(q),Z+np.clip(pole[0]/max(.08,np.linalg.norm(pole)),-.23,.23)*X)
            rotation = foot.yaw @ turn(X,np.deg2rad(foot.pitch(q)))
            p.orient(c,rotation @ foot.base)
            p.orient(foot.toe,rotation @ turn(X,foot.hinge(q)) @ foot.toe_base)
            if not armed:
                # The arms anticipate the transfer and give a little balance on
                # descent. Keep most of the operative's own shoulder and elbow phrasing.
                arm,elbow,hand = rig.arms[i]
                delta = align(p.xyz[elbow]-p.xyz[arm],at[INDEX[side+"ForeArm"]]-at[INDEX[side+"Arm"]])
                axis_vec = unit(p.xyz[elbow]-p.xyz[arm])
                p.orient(arm,align(axis_vec,unit(.74*axis_vec+.26*(delta @ axis_vec))) @ p.basis[arm])
        return p
