"""Fit a recorded stride to the shoe soles and preserve the swinging leg's joint angles."""
import numpy as np
from scipy.optimize import brentq

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, turn
from street_walk import Footfall

X, Y, Z = AXES


def smooth(t):
    t = np.clip(t, 0., 1.)
    return t*t*(3.-2.*t)


def rows(v):
    return v/np.linalg.norm(v, axis=1)[:, None]


def support_plane(offsets):
    # The idle pose splays and pitches the boots. Find the shoe's long axis from
    # its lower half, then level the load-bearing heel and ball on the same plane.
    low = offsets[:,1] < np.median(offsets[:,1])
    _, axes = np.linalg.eigh(np.cov(offsets[low][:,[0,2]].T))
    forward = axes[:,-1]*np.sign(axes[1,-1])
    straight = turn(Y,-np.arctan2(forward[0],forward[1]))
    v = offsets @ straight.T
    z = (v[:,2]-v[:,2].min())/np.ptp(v[:,2])
    heel, ball = z<.40, (z>.61)&(z<.94)
    def difference(pitch):
        y = v[:,1]*np.cos(pitch)-v[:,2]*np.sin(pitch)
        return y[heel].min()-y[ball].min()
    level = brentq(difference,-.85,.85)
    return turn(X,level) @ straight


class Shoe:
    def __init__(self, rig, side, sample, phase, kind):
        idle = rig.idle
        self.ankle = rig.legs[side][-1]
        prefix = SIDES[side]
        self.toe = rig.asset.names.get(prefix+"Toes",rig.asset.names.get(prefix+"ToeBase"))
        offsets = rig.feet[side]-idle.xyz[self.ankle]
        self.flat = support_plane(offsets)
        neutral = offsets @ self.flat.T
        tread = neutral[neutral[:,1]<np.quantile(neutral[:,1],.36)]
        self.width = np.ptp(tread[:,0])
        pivot = self.flat @ (idle.xyz[self.toe]-idle.xyz[self.ankle])
        toe_weight = np.asarray(rig.shoes[side].toe_weights)[:,None]
        f, t = (sample[:,INDEX[prefix+n]] for n in ("Foot","ToeBase"))
        ray = t-f
        strike = np.argmax(f[:,2]-sample[:,0,2])
        self.walk = Footfall(rig.role,phase,strike) if kind=="walk" and rig.role in ("fixer","enforcer") else None
        # Index from forward reach. Heel strike is slightly later during a run.
        timing = (phase-phase[strike]+.20)%1.-.20
        run = kind=="run"
        on, off = (.075,.345) if run else (0.,self.walk.stance if self.walk else .62)
        self.support = smooth((timing-on+.06)/.085)*smooth((off+.045-timing)/.095)
        self.hold = smooth((timing-on+.16)/.10)*smooth((off+.105-timing)/.085)
        flight = ((phase-phase[strike]-off)%1.)/(1.+on-off)
        # The sole clears the ground while the shoe travels back to its next print.
        # This is a minimum envelope; the measured swing can lift the foot further.
        high = (.24 if run else .064) * (.85 if rig.role=="fixer" else 1.)
        self.clearance = high*np.sin(np.pi*np.minimum(flight,1.))**1.20
        midstance = (timing>on+.07)&(timing<on+.18)
        heel_angle = np.arctan2(ray[:,1],np.linalg.norm(ray[:,[0,2]],axis=1))
        pitch = np.median(heel_angle[midstance])-heel_angle
        if rig.role=="fixer":
            pitch = np.where(pitch<0.,.52*pitch,.72*pitch)
        # Prevent a folded ankle from turning the shoe upside down in flight.
        pitch = np.clip(pitch,-.48,1.31)
        if self.walk:
            pitch = self.walk.pitch
            self.clearance = self.walk.clearance
        yaw = np.median(np.arctan2(ray[midstance,0],ray[midstance,2]))
        self.yaw = float(np.clip(yaw,-.14,.14))
        toe_limit = .30 if rig.role=="fixer" else .62
        hinge = -np.minimum(toe_limit,np.maximum(0.,pitch-.045)*.83)*smooth((off+.19-timing)/.18)
        self.angles = np.column_stack((pitch,hinge))
        # Follow a point on the same piece of rubber between consecutive frames.
        # The bearing point can travel from heel to forefoot as the heel rises.
        points = []
        for tilt, toe in self.angles:
            rolled = neutral + toe_weight*((neutral-pivot) @ (turn(X,toe)-np.eye(3)).T)
            points.append(rolled @ (turn(Y,self.yaw) @ turn(X,tilt)).T)
        points = np.array(points)
        self.floor = .002-points[:,:,1].min(axis=1)
        self.hinge_axis = turn(Y,self.yaw) @ X
        if self.walk:
            self.rolled = self.walk.roll(points)
            heel = points[self.walk.strike]
            heel = heel[heel[:,2]<heel[:,2].min()+.25*np.ptp(heel[:,2])]
            self.heel_centre = np.median(heel[heel[:,1]<heel[:,1].min()+.022,0])
            return
        origin = on+(off-on)*.5
        centre = int(np.argmin(abs(timing-origin)))
        count = len(phase)
        self.rolled = np.zeros((count,3))
        self.roll_phase = (phase-phase[centre]+.5)%1.-.5
        order = np.argsort(self.roll_phase)
        for before,after in zip(order,order[1:]):
            y = .5*(points[before,:,1]+points[after,:,1])
            bearing = np.exp(-(y-y.min())/.002)
            delta = np.average(points[after]-points[before],weights=bearing,axis=0)
            self.rolled[after] = self.rolled[before]-delta
        self.rolled -= self.rolled[centre]


class GroundStride:
    def __init__(self, take, sample):
        rig, kind, phase = take.rig, take.kind, take.phase
        idle, count = rig.idle, len(phase)
        self.rig = rig
        self.shoes = [Shoe(rig,i,sample,phase,kind) for i in range(2)]
        tracks, free_height, directions, lengths, anchors = [], [], [], [], []
        nav = np.array([take.scale,take.scale,take.fore_aft])
        root = sample[:,INDEX["Hips"]]*nav
        narrow_heels = kind=="walk" and rig.role=="fixer"
        if narrow_heels:
            # Shift the weight over the standing heel, peaking as the free foot passes.
            root[:,0] = .25*(root[:,0]-root[:,0].mean())+.026*np.sin(take.carriage.beat(phase)-.12)
        for i, side in enumerate(SIDES):
            shoe = self.shoes[i]
            thigh,knee,ankle = rig.legs[i]
            a,b,c = (sample[:,INDEX[side+n]] for n in ("UpLeg","Leg","Foot"))
            length = np.linalg.norm(idle.xyz[[knee,ankle]]-idle.xyz[[thigh,knee]],axis=1)
            lengths.append(length)
            upper,lower = rows(b-a),rows(c-b)
            directions.append((upper,lower))
            # The unconstrained swing follows the captured thigh and shin angles.
            free_height.append(length[0]*upper[:,1]+length[1]*lower[:,1])
            hip_offset = idle.xyz[thigh]-idle.xyz[rig.hip]
            hip = np.array([take.pelvis_frame(s,q) @ take.rest_hip.T @ hip_offset for s,q in zip(sample,phase)])
            anchors.append(hip)
            track = c*nav
            if shoe.walk:
                shoe.walk.fit_track(track,shoe.rolled,root+hip,length.sum(),take.travel)
                if narrow_heels:
                    track[:,0] = shoe.walk.heel_lane(1. if i==0 else -1.,shoe.width,shoe.heel_centre,shoe.rolled)
            else:
                roll = shoe.rolled.copy()
                roll[:,2] -= take.travel*shoe.roll_phase
                offset = np.average(track-roll,axis=0,weights=shoe.support**2)
                track += shoe.hold[:,None]*(roll+offset-track)
            tracks.append(track)
        # Fit to tread widths, independent of the capture subject's hip sockets.
        # Copying the hip-width difference into ankle positions can cross both legs.
        if not narrow_heels:
            sep = tracks[0][:,0]-tracks[1][:,0]
            clearance = sum(s.width for s in self.shoes)*.5 + (.032 if rig.role=="enforcer" else .014)
            widen = max(0.,clearance-sep.min())
            centre = .5*(tracks[0][:,0]+tracks[1][:,0]).mean()
            for sign,track in zip((1.,-1.),tracks):
                track[:,0] += sign*.5*widen-centre
        weights = np.array([s.support for s in self.shoes])**2
        heights = []
        for i,shoe in enumerate(self.shoes):
            upper,lower = directions[i]
            flex = np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
            # Maintain a soft knee at full extension, including the instant both
            # boots exchange the body's weight. Keep each take's loading response.
            if shoe.walk:
                # A planted leg supports the body. Let the shin straighten as
                # the hips pass above the boot, before the rear heel rises.
                flex *= .57 if rig.role=="fixer" else .62
            flex = np.sqrt(flex*flex+np.deg2rad(9.)**2)
            a,b = lengths[i]
            span2 = a*a+b*b+2*a*b*np.cos(flex)
            dx,dz = (tracks[i]-root-anchors[i])[:,[0,2]].T
            heights.append(self.shoes[i].floor+np.sqrt(np.maximum(.01,span2-dx*dx-dz*dz))-anchors[i][:,1])
        denom = weights.sum(axis=0)
        # Keep the performer's pelvis arc in flight and interpolate its correction
        # across takeoff, where no foot is holding the body at a prescribed height.
        shift = np.sum(weights*(heights-root[:,1]),axis=0)/np.maximum(.001,denom)
        contact = denom>.12
        correction = np.interp(phase,phase[contact],shift[contact],period=1.)
        correction = (.25*np.roll(correction,1)+.5*correction+.25*np.roll(correction,-1))
        root[:,1] += correction
        # During double support both heels have to be reachable from one pelvis.
        # Ease into the lower of the two reachable heights ahead of the transfer.
        drop = np.zeros(count)
        for i, shoe in enumerate(self.shoes):
            hip = root+anchors[i]
            dx,dz = (tracks[i]-hip)[:,[0,2]].T
            a,b = lengths[i]
            cap2 = a*a+b*b+2*a*b*np.cos(np.deg2rad(12.))
            excess = hip[:,1]-np.sqrt(np.maximum(.01,cap2-dx*dx-dz*dz))-shoe.floor
            drop = np.maximum(drop,shoe.support*excess)
        root[:,1] -= np.maximum.reduce([np.roll(drop,j)-abs(j)*.002 for j in range(-6,7)])
        self.root = take.periodic(root)
        self.targets, self.poles, self.rotations = [], [], []
        self.reach2 = []
        for i,shoe in enumerate(self.shoes):
            hip = root+anchors[i]
            upper,lower = directions[i]
            swing_height = free_height[i]+hip[:,1]
            target = tracks[i].copy()
            # Retain a clearance under the swing toe until just before the heel
            # arrives. The support ankle is measured from this model's own sole.
            lift = shoe.clearance if shoe.walk else np.maximum(shoe.clearance,(1.-shoe.support)*np.maximum(swing_height-shoe.floor,0.))
            target[:,1] = shoe.floor+lift
            # A longer front step must not snap into a straight leg at heel strike.
            dx,dz = (target-hip)[:,[0,2]].T
            a,b = lengths[i]
            cap2 = a*a+b*b+2*a*b*np.cos(np.deg2rad(9.))
            target[:,1] = np.maximum(target[:,1],hip[:,1]-np.sqrt(np.maximum(.01,cap2-dx*dx-dz*dz)))
            if shoe.walk:
                # Start folding the unloaded knee as soon as the heel leaves.
                # Matching just the height of the sole can leave a straight leg
                # trailing behind for several frames, followed by a sudden tuck.
                t = shoe.walk.time
                airborne = smooth((t-shoe.walk.stance)/.12)*smooth((1.-t)/.12)
                bend = .82*np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
                folded = a*a+b*b+2*a*b*np.cos(bend)
                ankle = hip[:,1]-np.sqrt(np.maximum(.01,folded-dx*dx-dz*dz))
                target[:,1] += airborne*np.maximum(0.,ankle-target[:,1])
            self.reach2.append(cap2)
            # An extended leg has an ill-defined bend axis. Carry the knee's
            # outboard direction through that instant, with no reversal on landing.
            lateral = (upper[:,0]-lower[:,0])/np.maximum(.24,upper[:,2]-lower[:,2])
            poles = np.stack((np.clip(lateral,-.4,.4),np.zeros(count),np.ones(count)),axis=1)
            self.targets.append(take.periodic(target))
            self.poles.append(take.periodic(poles))
            self.rotations.append(take.periodic(shoe.angles))

    def place(self, pose, phase):
        rig = self.rig
        # Recheck the interpolated pose. The furthest point of the swing can
        # fall between two capture frames, particularly with asymmetric boots.
        targets = [curve(phase) for curve in self.targets]
        drop = 0.
        for i, (thigh,_,_) in enumerate(rig.legs):
            dx,dy,dz = pose.xyz[thigh]-targets[i]
            drop = max(drop,dy-np.sqrt(max(.01,self.reach2[i]-dx*dx-dz*dz)))
        if drop>0.:
            pose.move(rig.hip,-drop*Y)
        for i,shoe in enumerate(self.shoes):
            idle = rig.idle
            tilt,hinge = self.rotations[i](phase)
            rotation = turn(Y,shoe.yaw) @ turn(X,tilt) @ shoe.flat
            pose.limb(rig.legs[i],targets[i],self.poles[i](phase))
            pose.orient(shoe.ankle,rotation @ idle.basis[shoe.ankle])
            pose.orient(shoe.toe,turn(shoe.hinge_axis,hinge) @ rotation @ idle.basis[shoe.toe])
