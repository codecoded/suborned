"""Fit a recorded stride to the shoe soles and preserve the swinging leg's joint angles."""
import numpy as np
from scipy.optimize import brentq

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, turn
from street_walk import Footfall, rolling_contact

X, Y, Z = AXES
MAX_RECOVERY_PITCH = np.deg2rad(118.)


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


class SoleFrame:
    """Neutral shoe frame and flex at the ball, measured on the shipping skin."""
    def __init__(self, rig, side, bind=False):
        self.ankle = rig.legs[side][-1]
        prefix = SIDES[side]
        self.toe = rig.asset.names.get(prefix+"Toes",rig.asset.names.get(prefix+"ToeBase"))
        # A posed idle can already have a bent toe and a twisted heel.
        # Use the undeformed shoe when fitting a new stance to its tread.
        rest = rig.asset.pose(None) if bind or rig.role=="fixer" else rig.idle
        offsets = rig.shoes[side].vertices(rest)-rest.xyz[self.ankle]
        flat = support_plane(offsets)
        self.base = flat @ rest.basis[self.ankle]
        self.toe_base = flat @ rest.basis[self.toe]
        self.neutral = offsets @ flat.T
        self.pivot = flat @ (rest.xyz[self.toe]-rest.xyz[self.ankle])
        self.weight = np.asarray(rig.shoes[side].toe_weights)[:,None]

    def points(self, tilt, hinge, yaw):
        bent = self.neutral+self.weight*((self.neutral-self.pivot) @ (turn(X,hinge)-np.eye(3)).T)
        return bent @ (turn(Y,yaw) @ turn(X,tilt)).T

    def orient(self, pose, tilt, hinge, yaw):
        rotation = turn(Y,yaw) @ turn(X,tilt)
        pose.orient(self.ankle,rotation @ self.base)
        pose.orient(self.toe,rotation @ turn(X,hinge) @ self.toe_base)


class Shoe(SoleFrame):
    def __init__(self, rig, side, sample, phase, kind):
        run = kind=="run"
        level_walk = kind=="walk" and rig.role in ("scout","tech")
        super().__init__(rig,side,bind=run or level_walk)
        prefix = SIDES[side]
        tread = self.neutral[self.neutral[:,1]<np.quantile(self.neutral[:,1],.36)]
        self.width = np.ptp(tread[:,0])
        f, t = (sample[:,INDEX[prefix+n]] for n in ("Foot","ToeBase"))
        ray = t-f
        strike = np.argmax(f[:,2]-sample[:,0,2])
        if level_walk:
            # After maximum forward reach the heel is still descending.
            strike = (strike+1)%len(phase)
        self.walk = None
        if kind=="walk":
            tip = sample[:,INDEX[prefix+"ToeEnd"]]
            self.walk = Footfall(phase,strike,rig.role,f,t,tip)
        # Index from forward reach. Heel strike is slightly later during a run.
        timing = (phase-phase[strike]+.20)%1.-.20
        on, off = ((.045,.285) if rig.role=="scout" else (.055,.325)) if run else (0.,self.walk.stance)
        self.support = smooth((timing-on+.06)/.085)*smooth((off+.045-timing)/.095)
        flight = ((phase-phase[strike]-off)%1.)/(1.+on-off)
        midstance = (timing>on+.07)&(timing<on+.18)
        heel_angle = np.arctan2(ray[:,1],np.linalg.norm(ray[:,[0,2]],axis=1))
        pitch = np.median(heel_angle[midstance])-heel_angle
        if rig.role=="fixer":
            pitch = np.where(pitch<0.,.52*pitch,.72*pitch)
        # Prevent a folded ankle from turning the shoe upside down in flight.
        pitch = np.clip(pitch,-.48,1.31)
        if run:
            # Continue the foot's turn around the ankle as the calf folds.
            # A projected toe vector reverses when the heel passes vertical.
            shin = sample[:,INDEX[prefix+"Leg"]]-f
            recovery = np.clip(flight,0.,1.)
            self.air = smooth(recovery/.21)*smooth((1.-recovery)/.25)
            self.clearance = .045*np.sin(np.pi*recovery)**1.2
            neutral_angle = np.deg2rad(91.)-np.arctan2(shin[:,1],shin[:,2])
            pitch = np.maximum(pitch,np.deg2rad(-11.))
            pitch += self.air*(np.clip(neutral_angle,-.23,MAX_RECOVERY_PITCH)-pitch)
        if self.walk:
            pitch = self.walk.pitch
            self.clearance = self.walk.clearance
        yaw = np.median(np.arctan2(ray[midstance,0],ray[midstance,2]))
        self.yaw = float(np.clip(yaw,-.14,.14))
        if level_walk:
            hinge = self.walk.hinge
        else:
            toe_limit = .30 if rig.role=="fixer" else .62
            hinge = -np.minimum(toe_limit,np.maximum(0.,pitch-.045)*.83)*smooth((off+.19-timing)/.18)
        self.angles = np.column_stack((pitch,hinge))
        # Follow a point on the same piece of rubber between consecutive frames.
        # The bearing point can travel from heel to forefoot as the heel rises.
        points = np.array([self.points(tilt,toe,self.yaw) for tilt,toe in self.angles])
        self.floor = .002-points[:,:,1].min(axis=1)
        if self.walk:
            self.rolled = rolling_contact(points,self.walk.time,self.walk.progress)
            return
        self.time = (phase-phase[strike]-on)%1.
        self.swing = np.clip((self.time-(off-on))/(1.-(off-on)),0.,1.)
        self.progress = smooth(self.swing)
        self.rolled = rolling_contact(points,self.time,self.progress)
        self.strike = int(np.argmin(self.time))


def running_ankle(upper, lower, lengths, role):
    """The two captured segments give one ankle position in the hip's frame."""
    thigh = np.arctan2(upper[:,2],-upper[:,1])
    calf = np.arctan2(lower[:,2],-lower[:,1])
    bend = (thigh-calf+np.pi)%(2.*np.pi)-np.pi
    # Ease the largest rear heel folds and forward thigh swings to suit the
    # street pace. The capture still determines when each segment swings.
    start = np.deg2rad(88.)
    span = np.deg2rad({"scout":33.,"tech":24.,"fixer":23.,"enforcer":20.}[role])
    softened = np.minimum(bend,start)+span*np.tanh(np.maximum(bend-start,0.)/span)
    lead, ease = np.deg2rad([35.,15.])
    thigh = np.minimum(thigh,lead)+ease*np.tanh(np.maximum(thigh-lead,0.)/ease)
    calf = thigh-softened

    def segment(direction, angle):
        sagittal = np.hypot(direction[:,1],direction[:,2])
        return np.column_stack((direction[:,0],-sagittal*np.cos(angle),sagittal*np.sin(angle)))

    return lengths[0]*segment(upper,thigh)+lengths[1]*segment(lower,calf)


class GroundStride:
    def __init__(self, take, sample, shoes):
        rig, kind, phase = take.rig, take.kind, take.phase
        idle, count = rig.idle, len(phase)
        self.rig = rig
        self.shoes = shoes
        tracks, recovery, directions, lengths, anchors = [], [], [], [], []
        nav = np.array([take.scale,take.scale,take.fore_aft])
        root = sample[:,INDEX["Hips"]]*nav
        for i, side in enumerate(SIDES):
            shoe = self.shoes[i]
            thigh,knee,ankle = rig.legs[i]
            a,b,c = (sample[:,INDEX[side+n]] for n in ("UpLeg","Leg","Foot"))
            length = np.linalg.norm(idle.xyz[[knee,ankle]]-idle.xyz[[thigh,knee]],axis=1)
            lengths.append(length)
            upper,lower = rows(b-a),rows(c-b)
            directions.append((upper,lower))
            hip_offset = idle.xyz[thigh]-idle.xyz[rig.hip]
            hip = np.array([take.pelvis_frame(s) @ take.rest_hip.T @ hip_offset for s in sample])
            anchors.append(hip)
            track = c*nav
            if shoe.walk:
                swing_z = None if rig.role=="enforcer" else length[0]*upper[:,2]+length[1]*lower[:,2]
                shoe.walk.fit_track(track,shoe.rolled,root+hip,length.sum(),take.travel,swing_z)
            else:
                # Place the print at weight acceptance. Using the ankle's
                # furthest forward point here leaves the leg trailing at takeoff.
                front = .27*length.sum()
                track[:,2] = ((root+hip)[shoe.strike,2]+front
                              +take.travel*(shoe.progress-shoe.time)+shoe.rolled[:,2])
                arc = running_ankle(upper,lower,length,rig.role)
                recovery.append(arc)
                track[:,2] += shoe.air*((root+hip)[:,2]+arc[:,2]-track[:,2])
                lateral = track[:,0].copy()
                track[:,0] = (lateral[shoe.strike]+shoe.rolled[:,0]
                              +np.sin(np.pi*shoe.swing)**2*(lateral-lateral[shoe.strike]))
            tracks.append(track)
        # Fit to tread widths, independent of the capture subject's hip sockets.
        # Copying the hip-width difference into ankle positions can cross both legs.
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
            if shoe.walk and shoe.walk.loading_bend is not None:
                flex = shoe.walk.loading_bend
            else:
                flex = np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
                if shoe.walk:
                    flex *= .62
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
        if kind=="run":
            # Set the body's altitude from the loaded legs but retain the
            # recorded vertical rhythm across the airborne interval.
            measured = sample[:,INDEX["Hips"],1]*take.scale
            root[:,1] = np.average(root[:,1]-measured,weights=denom)+measured
        # During double support both heels have to be reachable from one pelvis.
        # Ease into the lower of the two reachable heights ahead of the transfer.
        drop = np.zeros(count)
        for i, shoe in enumerate(self.shoes):
            hip = root+anchors[i]
            dx,dz = (tracks[i]-hip)[:,[0,2]].T
            a,b = lengths[i]
            knee_limit = np.deg2rad(12.)
            if shoe.walk and shoe.walk.loading_bend is not None:
                # Both legs share the low point of double support. Leave the
                # trailing knee room to fold while its toe still holds the floor.
                knee_limit = np.maximum(knee_limit, shoe.walk.loading_bend)
            cap2 = a*a+b*b+2*a*b*np.cos(knee_limit)
            excess = hip[:,1]-np.sqrt(np.maximum(.01,cap2-dx*dx-dz*dz))-shoe.floor
            drop = np.maximum(drop,shoe.support*excess)
        root[:,1] -= np.maximum.reduce([np.roll(drop,j)-abs(j)*.002 for j in range(-6,7)])
        self.root = take.periodic(root)
        self.targets, self.poles, self.rotations = [], [], []
        self.reach2 = []
        for i,shoe in enumerate(self.shoes):
            hip = root+anchors[i]
            upper,lower = directions[i]
            target = tracks[i].copy()
            target[:,1] = shoe.floor+shoe.clearance
            if kind=="run":
                free_ankle = hip[:,1]+recovery[i][:,1]
                target[:,1] += shoe.air*(free_ankle-target[:,1])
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
                extra = np.maximum(0.,ankle-target[:,1])
                if shoe.walk.loading_bend is not None:
                    # Rolling off the toe already raises the ankle. Preserve
                    # the calf fold without hoisting the whole boot a second time.
                    extra = .025*np.tanh(extra/.025)
                target[:,1] += airborne*extra
            self.reach2.append(cap2)
            # An extended leg has an ill-defined bend axis. Carry the knee's
            # outboard direction through that instant, with no reversal on landing.
            lateral = (upper[:,0]-lower[:,0])/np.maximum(.24,upper[:,2]-lower[:,2])
            lateral = np.clip(lateral,-.4,.4)
            if kind=="run":
                # With the calf tucked, a small twist at the hip can carry the
                # knee across the other thigh. Track each boot's own lane.
                lateral = (.055 if i==0 else -.055)+.15*lateral
            poles = np.stack((lateral,np.zeros(count),np.ones(count)),axis=1)
            if kind=="run":
                self.fit_running_ankle(shoe,hip,target,poles,lengths[i],cap2)
            self.targets.append(take.periodic(target))
            self.poles.append(take.periodic(poles))
            self.rotations.append(take.periodic(shoe.angles))

    @staticmethod
    def fit_running_ankle(shoe, hip, target, poles, lengths, reach2):
        # Solve the same two-bone triangle used for the baked pose. A neutral
        # foot follows the calf through recovery; the measured toe clearance
        # couples ankle height and tilt, so settle the two together.
        a,b = lengths
        original = shoe.angles[:,0].copy()
        horizontal = ((target-hip)[:,[0,2]]**2).sum(1)
        altitude = np.maximum(target[:,1],hip[:,1]-np.sqrt(np.maximum(.01,reach2-horizontal)))
        for _ in range(3):
            ray = target-hip
            distance = np.linalg.norm(ray,axis=1)
            direction = ray/distance[:,None]
            plane = rows(poles-direction*(direction*poles).sum(1)[:,None])
            along = (a*a-b*b+distance**2)/(2.*distance)
            knee = hip+direction*along[:,None]+plane*np.sqrt(np.maximum(0.,a*a-along*along))[:,None]
            shin = knee-target
            neutral = np.deg2rad(91.)-np.arctan2(shin[:,1],shin[:,2])
            tilt = original+shoe.air*(np.clip(neutral,-.23,MAX_RECOVERY_PITCH)-original)
            shoe.angles[:,0] = tilt
            for k in np.flatnonzero(shoe.air>0.):
                sole = shoe.points(tilt[k],shoe.angles[k,1],shoe.yaw)[:,1].min()
                target[k,1] = max(altitude[k],.002+shoe.clearance[k]-sole)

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
            tilt,hinge = self.rotations[i](phase)
            pose.limb(rig.legs[i],targets[i],self.poles[i](phase))
            shoe.orient(pose,tilt,hinge,shoe.yaw)
