"""Fit a recorded stride to the shoe soles and preserve the swinging leg's joint angles."""
import numpy as np
from scipy.optimize import brentq

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, turn
from street_walk import Footfall, rolling_contact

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


class SoleFrame:
    """Neutral shoe frame and flex at the ball, measured on the shipping skin."""
    def __init__(self, rig, side, bind=False):
        self.ankle = rig.legs[side][-1]
        prefix = SIDES[side]
        self.toe = rig.asset.names.get(prefix+"Toes",rig.asset.names.get(prefix+"ToeBase"))
        # Fixer's idle lifts and splays the heel, and bends the toe already.
        # Her bind mesh has the heel tip and the ball on the same level.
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
        super().__init__(rig,side,bind=kind=="run")
        prefix = SIDES[side]
        tread = self.neutral[self.neutral[:,1]<np.quantile(self.neutral[:,1],.36)]
        self.width = np.ptp(tread[:,0])
        f, t = (sample[:,INDEX[prefix+n]] for n in ("Foot","ToeBase"))
        ray = t-f
        strike = np.argmax(f[:,2]-sample[:,0,2])
        self.walk = Footfall(phase,strike,rig.role) if kind=="walk" else None
        # Index from forward reach. Heel strike is slightly later during a run.
        timing = (phase-phase[strike]+.20)%1.-.20
        run = kind=="run"
        on, off = ((.045,.285) if rig.role=="scout" else (.055,.325)) if run else (0.,self.walk.stance)
        self.support = smooth((timing-on+.06)/.085)*smooth((off+.045-timing)/.095)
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
        if run:
            # Continue the foot's turn around the ankle as the calf folds.
            # A projected toe vector reverses when the heel passes vertical.
            shin = sample[:,INDEX[prefix+"Leg"]]-f
            recovery = np.clip(flight,0.,1.)
            self.air = smooth(recovery/.21)*smooth((1.-recovery)/.25)
            neutral_angle = np.deg2rad(91.)-np.arctan2(shin[:,1],shin[:,2])
            pitch = np.maximum(pitch,np.deg2rad(-11.))
            pitch += self.air*(np.clip(neutral_angle,-.23,1.46)-pitch)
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


class GroundStride:
    def __init__(self, take, sample):
        rig, kind, phase = take.rig, take.kind, take.phase
        idle, count = rig.idle, len(phase)
        self.rig = rig
        self.shoes = [Shoe(rig,i,sample,phase,kind) for i in range(2)]
        tracks, free_height, directions, lengths, anchors = [], [], [], [], []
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
            # The unconstrained swing follows the captured thigh and shin angles.
            free_height.append(length[0]*upper[:,1]+length[1]*lower[:,1])
            hip_offset = idle.xyz[thigh]-idle.xyz[rig.hip]
            hip = np.array([take.pelvis_frame(s) @ take.rest_hip.T @ hip_offset for s in sample])
            anchors.append(hip)
            track = c*nav
            if shoe.walk:
                shoe.walk.fit_track(track,shoe.rolled,root+hip,length.sum(),take.travel)
            else:
                # Place the print at weight acceptance. Using the ankle's
                # furthest forward point here leaves the leg trailing at takeoff.
                front = .27*length.sum()
                track[:,2] = ((root+hip)[shoe.strike,2]+front
                              +take.travel*(shoe.progress-shoe.time)+shoe.rolled[:,2])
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
            flex = np.arccos(np.clip((upper*lower).sum(1),-1.,1.))
            # Maintain a soft knee at full extension, including the instant both
            # boots exchange the body's weight. Keep each take's loading response.
            if shoe.walk:
                # A planted leg supports the body. Let the shin straighten as
                # the hips pass above the boot, before the rear heel rises.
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
        elif rig.role in ("scout","tech"):
            # Their shorter steps require less rise over the supporting leg.
            # Lift the lowest hip positions while keeping the extended leg reachable.
            root[:,1] += .32*(root[:,1].max()-root[:,1])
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
            if kind=="run":
                # Scale the free heel recovery to the runner's pace and costume.
                # Keep the original time of peak height and the release envelope.
                recovery = {"scout":.48,"tech":.76,"fixer":.62,"enforcer":.52}[rig.role]
                lift = shoe.clearance+recovery*(lift-shoe.clearance)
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
            lateral = np.clip(lateral,-.4,.4)
            if kind=="run":
                # With the calf tucked, a small twist at the hip can carry the
                # knee across the other thigh. Track each boot's own lane.
                lateral = (.055 if i==0 else -.055)+.15*lateral
            poles = np.stack((lateral,np.zeros(count),np.ones(count)),axis=1)
            if kind=="run":
                self.fit_running_ankle(shoe,hip,target,poles,lengths[i],lift,cap2)
            self.targets.append(take.periodic(target))
            self.poles.append(take.periodic(poles))
            self.rotations.append(take.periodic(shoe.angles))

    @staticmethod
    def fit_running_ankle(shoe, hip, target, poles, lengths, clearance, reach2):
        # Solve the same two-bone triangle used for the baked pose. A neutral
        # foot follows the calf through recovery; the measured toe clearance
        # couples ankle height and tilt, so settle the two together.
        a,b = lengths
        original = shoe.angles[:,0].copy()
        horizontal = ((target-hip)[:,[0,2]]**2).sum(1)
        reachable = hip[:,1]-np.sqrt(np.maximum(.01,reach2-horizontal))
        for _ in range(3):
            ray = target-hip
            distance = np.linalg.norm(ray,axis=1)
            direction = ray/distance[:,None]
            plane = rows(poles-direction*(direction*poles).sum(1)[:,None])
            along = (a*a-b*b+distance**2)/(2.*distance)
            knee = hip+direction*along[:,None]+plane*np.sqrt(np.maximum(0.,a*a-along*along))[:,None]
            shin = knee-target
            neutral = np.deg2rad(91.)-np.arctan2(shin[:,1],shin[:,2])
            tilt = original+shoe.air*(np.clip(neutral,-.23,1.46)-original)
            shoe.angles[:,0] = tilt
            for k in np.flatnonzero(shoe.air>0.):
                sole = shoe.points(tilt[k],shoe.angles[k,1],shoe.yaw)[:,1].min()
                target[k,1] = max(reachable[k],.002+clearance[k]-sole)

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
