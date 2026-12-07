"""Fit a level walk to the character's shoes, standing posture and travel distance."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, turn, unit

X, Y, Z = AXES


class WalkCarriage:
    """Tie the body's turn and weight transfer to the two recorded heel strikes."""
    def __init__(self, rig, phase, sample):
        hips_z = sample[:,INDEX["Hips"],2]
        strikes = [phase[np.argmax(sample[:,INDEX[side+"Foot"],2]-hips_z)] for side in SIDES]
        half_stride_error = (strikes[1]-strikes[0]) % 1. - .5
        self.left_strike = strikes[0]+.5*half_stride_error
        self.shoulder_arc = np.deg2rad({"enforcer":6.5, "tech":6.}[rig.role])

    def beat(self, phase):
        return 2.*np.pi*(phase-self.left_strike)

    def shoulders(self, rig, pose, phase, armed):
        beat = self.beat(phase)
        left, right = (arm[0] for arm in rig.arms)
        line = unit(pose.xyz[left]-pose.xyz[right])
        yaw = np.arctan2(line[2],line[0])
        roll = np.arcsin(line[1])
        lead = np.cos(beat-.10)
        if armed:
            # Turn the whole grip with the chest, keeping the ready stance.
            yaw -= .28*self.shoulder_arc*lead
        else:
            yaw = .15*yaw-self.shoulder_arc*lead
        target = np.array([np.cos(yaw)*np.cos(roll), np.sin(roll), np.sin(yaw)*np.cos(roll)])
        axis = np.cross(line,target)
        angle = np.arctan2(np.linalg.norm(axis),np.dot(line,target))
        # Share the turn over the waist and ribs. Rotating only the upper arms
        # changes the hands while the shoulder caps stay fixed on the costume.
        for joint, share in ((rig.spine,.34),(rig.chest,.66)):
            pose.orient(joint,turn(axis,angle*share) @ pose.basis[joint])


def rolling_contact(points, time, progress):
    # Integrate motion of the loaded patch of rubber, including the toe hinge.
    # Close the integral in flight so the ankle has no jump at the loop seam.
    following = np.roll(points, -1, axis=0)
    height = .5*(points[:,:,1]+following[:,:,1])
    load = np.exp(-(height-height.min(axis=1)[:,None])/.002)
    delta = ((points-following)*load[:,:,None]).sum(1)/load.sum(1)[:,None]
    order = np.argsort(time)
    offset = np.zeros((len(order), 3))
    offset[order[1:]] = np.cumsum(delta[order[:-1]], axis=0)
    return offset-progress[:,None]*delta.sum(0)


class Footfall:
    def __init__(self, phase, strike, role, ankle, ball, tip):
        self.time = (phase-phase[strike]) % 1.
        if role=="enforcer":
            self.stance = .565
        else:
            # The toe marker reaches the floor for the last time as weight
            # leaves it. The ankle is already rising well before this frame.
            toe_y = self.filter_samples(tip[:,1])
            release = (self.time>.48)&(self.time<.69)
            self.stance = self.time[np.argmin(np.where(release,toe_y,np.inf))]
        swing = np.clip((self.time-self.stance)/(1.-self.stance), 0., 1.)
        # The print is fixed during stance. In flight its world position advances
        # monotonically to the next print with zero velocity at release and contact.
        self.progress = swing*swing*(3.-2.*swing)
        toe_up = np.clip(swing/.12, 0., 1.)
        heel_down = np.clip((1.-swing)/.12, 0., 1.)
        free = toe_up**2*(3.-2.*toe_up)*heel_down**2*(3.-2.*heel_down)
        arch = {"enforcer": .050, "scout": .041, "tech": .035}[role]
        if role!="enforcer":
            arch = arch*(1.-.62*swing)
        self.clearance = .021*free + arch*np.sin(np.pi*swing)**1.5
        self.forward_reach = {"enforcer": .36, "scout": .375, "tech": .365}[role]
        self.strike = strike
        # The fitted boot carries the middle of the step on its sole. Release
        # pressure over the ball, then return the heel to the next print.
        if role=="enforcer":
            times = [0., .085, .29, .45, self.stance, .65, .75, .84, .95, 1.]
            angles = [-11., 0., 0., 16., 45., 59., 39., 8., -11., -11.]
            self.pitch = np.deg2rad(PchipInterpolator(times, angles)(self.time))
            self.hinge = None
            self.loading_bend = None
        else:
            self.pitch, self.hinge = self.captured_roll(ankle, ball, tip)
            # Take weight on a soft, lengthened leg. The knee yields, extends
            # over the planted shoe and folds as the other heel takes the load.
            supports = [0., .105, .30, .425, self.stance, .78, .94, 1.]
            self.loading_bend = np.deg2rad(PchipInterpolator(
                supports,[13.,23.,11.,16.,32.,48.,15.,13.])(self.time))

    @staticmethod
    def filter_samples(values):
        return (np.roll(values,1)+4.*values+np.roll(values,-1))/6.

    def captured_roll(self, ankle, ball, tip):
        loaded = (self.time>.12)&(self.time<.28)
        def inclination(ray):
            angle = np.arctan2(-ray[:,1],np.hypot(ray[:,0],ray[:,2]))
            angle = self.filter_samples(angle)
            return angle-np.median(angle[loaded])
        heel = inclination(ball-ankle)
        toe = inclination(tip-ball)
        # Keep the recorded timing and angular velocity of the rear foot. The
        # hard toe cap limits how far it can turn up on the approaching step.
        limit, reserve = np.deg2rad([18.,7.])
        pitch = np.maximum(heel,-limit)-reserve*np.tanh(np.maximum(-heel-limit,0.)/reserve)
        pitch = np.minimum(pitch,np.deg2rad(68.))
        # During push-off the shoe bends at the ball while its toe still
        # bears weight. Once free, both segments follow the performer again.
        hinge = np.clip(toe-heel,np.deg2rad(-45.),np.deg2rad(5.))
        # The toe box relaxes in line with the boot as the free heel comes
        # down. The toe markers on the capture shoes can curl up much further.
        near_strike = np.minimum(self.time,1.-self.time)
        free_toe = np.clip(near_strike/.12,0.,1.)
        hinge *= free_toe**2*(3.-2.*free_toe)
        release = np.clip((self.time-self.stance)/.09,0.,1.)
        support = 1.-release**2*(3.-2.*release)
        loaded_hinge = -np.clip(pitch-np.deg2rad(2.),0.,np.deg2rad(40.))
        return pitch, hinge+support*(np.minimum(hinge,loaded_hinge)-hinge)

    def fit_track(self, track, roll, hips, leg_length, travel, swing_z=None):
        track[:,2] = (hips[self.strike,2]+self.forward_reach*leg_length
                      + travel*(self.progress-self.time)+roll[:,2])
        # Keep the performer's lateral swing while the foot is off the ground.
        lateral = track[:,0].copy()
        flight = np.clip((self.time-self.stance)/(1.-self.stance),0.,1.)
        weight = np.sin(np.pi*flight)**2
        track[:,0] = lateral[self.strike]+roll[:,0]+weight*(lateral-lateral[self.strike])
        if swing_z is not None:
            # Keep the heel behind the hip as the foot first leaves the ground.
            # At both ends of swing the rolling shoe still lands on its print.
            release = np.clip(flight/.22,0.,1.)
            land = np.clip((1.-flight)/.25,0.,1.)
            blend = .75*(release*release*(3.-2.*release))*(land*land*(3.-2.*land))
            track[:,2] += blend*(hips[:,2]+swing_z-track[:,2])


def pitch_segment(pose, joint, end, angle):
    """Adjust only sagittal pitch, retaining the captured turn and side bend."""
    ray = pose.xyz[end]-pose.xyz[joint]
    pose.orient(joint, turn(X, angle-np.arctan2(ray[2], ray[1])) @ pose.basis[joint])


def carry_torso(rig, pose, pitch, mean_pitch, armed):
    # Setting only the shoulder-to-hip line folds a long neck forward. Fit the
    # rib cage and neck separately on the shipping bones and leave the face level.
    chest = rig.chest
    neck = rig.asset.names["Neck"]
    movement = .65*(pitch-mean_pitch)
    pitch_segment(pose, rig.spine, chest, np.deg2rad(5.5)+movement)
    pitch_segment(pose, chest, neck, np.deg2rad(2.)+movement)
    pitch_segment(pose, neck, rig.head, np.deg2rad(7.)+.35*movement)
    if armed:
        return
    # The Enforcer's carbine idle retracts his shoulders. His coat can sit
    # square while his arms hang on either side, without craning his neck.
    for side, sign in (("Left", 1.), ("Right", -1.)):
        collar = rig.asset.names[side+"Shoulder"]
        pose.orient(collar, turn(Y,-sign*.19) @ pose.basis[collar])
