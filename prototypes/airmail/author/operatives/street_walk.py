"""Fit a level walk to the character's shoes, standing posture and travel distance."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from capture_cycle import INDEX, SIDES
from motion_rig import AXES, turn, unit

X, Y, Z = AXES


class WalkCarriage:
    """Tie the body's turn and weight transfer to the two recorded heel strikes."""
    def __init__(self, rig, phase, sample):
        self.role = rig.role
        hips_z = sample[:,INDEX["Hips"],2]
        strikes = [phase[np.argmax(sample[:,INDEX[side+"Foot"],2]-hips_z)] for side in SIDES]
        half_stride_error = (strikes[1]-strikes[0]) % 1. - .5
        self.left_strike = strikes[0]+.5*half_stride_error
        self.shoulder_arc = np.deg2rad({"fixer":10., "enforcer":6.5, "tech":6.}[rig.role])

    def beat(self, phase):
        return 2.*np.pi*(phase-self.left_strike)

    def fixer_pelvis(self, lateral, phase):
        beat = self.beat(phase)
        # The leading hip turns with the heel. Its rise comes later, as the
        # opposite foot passes the supporting leg and the weight settles.
        yaw = .2*np.arctan2(lateral[2],lateral[0])+np.deg2rad(6.8)*np.cos(beat)
        roll = .2*np.arcsin(unit(lateral)[1])+np.deg2rad(5.)*np.sin(beat-.12)
        return np.array([np.cos(yaw)*np.cos(roll), np.sin(roll), np.sin(yaw)*np.cos(roll)])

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
            if self.role=="fixer":
                roll = .18*roll-np.deg2rad(2.6)*np.sin(beat-.12)
        target = np.array([np.cos(yaw)*np.cos(roll), np.sin(roll), np.sin(yaw)*np.cos(roll)])
        axis = np.cross(line,target)
        angle = np.arctan2(np.linalg.norm(axis),np.dot(line,target))
        # Share the turn over the waist and ribs. Rotating only the upper arms
        # changes the hands while the shoulder caps stay fixed on the costume.
        for joint, share in ((rig.spine,.34),(rig.chest,.66)):
            pose.orient(joint,turn(axis,angle*share) @ pose.basis[joint])
        if self.role=="fixer":
            # Let the hips travel over the heel without taking the face all the
            # way across with them. Side-bend at the waist and keep the ribs level.
            ribs = pose.basis[rig.chest].copy()
            span = pose.xyz[rig.chest]-pose.xyz[rig.spine]
            shift = .65*pose.xyz[rig.hip,0]-pose.xyz[rig.head,0]
            target_sine = (span[0]+shift)/np.hypot(span[0],span[1])
            lean = np.arctan2(span[0],span[1])-np.arcsin(np.clip(target_sine,-.95,.95))
            pose.orient(rig.spine,turn(Z,np.clip(lean,-.14,.14)) @ pose.basis[rig.spine])
            pose.orient(rig.chest,ribs)


class Footfall:
    def __init__(self, role, phase, strike):
        heeled = role == "fixer"
        self.time = (phase-phase[strike]) % 1.
        self.stance = .55 if heeled else .565
        swing = np.clip((self.time-self.stance)/(1.-self.stance), 0., 1.)
        # The print is fixed during stance. In flight its world position advances
        # monotonically to the next print with zero velocity at release and contact.
        self.progress = swing*swing*(3.-2.*swing)
        toe_up = np.clip(swing/.12, 0., 1.)
        heel_down = np.clip((1.-swing)/.12, 0., 1.)
        free = toe_up**2*(3.-2.*toe_up)*heel_down**2*(3.-2.*heel_down)
        self.clearance = .021*free + (.040 if heeled else .050)*np.sin(np.pi*swing)**1.5
        self.forward_reach = .32 if heeled else .36   # fraction of leg length at contact
        self.strike = strike
        # The fitted boot carries the middle of the step on its sole. Release
        # pressure over the ball, then return the heel to the next print.
        times = [0., .085, .29, .45, self.stance, .65, .75, .84, .95, 1.]
        angles = [-7., 0., 0., 12., 33., 48., 33., 8., -7., -7.] if heeled else [
            -11., 0., 0., 16., 45., 59., 39., 8., -11., -11.]
        self.pitch = np.deg2rad(PchipInterpolator(times, angles)(self.time))

    def roll(self, points):
        # Integrate motion of the loaded patch of rubber, including the toe hinge.
        # Close the integral in flight so the ankle has no jump at the loop seam.
        following = np.roll(points, -1, axis=0)
        height = .5*(points[:,:,1]+following[:,:,1])
        load = np.exp(-(height-height.min(axis=1)[:,None])/.002)
        delta = ((points-following)*load[:,:,None]).sum(1)/load.sum(1)[:,None]
        order = np.argsort(self.time)
        offset = np.zeros((len(order), 3))
        offset[order[1:]] = np.cumsum(delta[order[:-1]], axis=0)
        return offset-self.progress[:,None]*delta.sum(0)

    def fit_track(self, track, roll, hips, leg_length, travel):
        track[:,2] = (hips[self.strike,2]+self.forward_reach*leg_length
                      + travel*(self.progress-self.time)+roll[:,2])
        # Keep the performer's lateral swing while the foot is off the ground.
        lateral = track[:,0].copy()
        swing = np.sin(np.pi*np.clip((self.time-self.stance)/(1.-self.stance),0.,1.))**2
        track[:,0] = lateral[self.strike]+roll[:,0]+swing*(lateral-lateral[self.strike])

    def heel_lane(self, side, tread_width, heel_centre, roll):
        # Set the heel down close to the centre line. The returning shoe arcs
        # around its planted partner while their lengths overlap, then comes in.
        swing = np.clip((self.time-self.stance)/(1.-self.stance),0.,1.)
        outside = .91*tread_width*np.sin(np.pi*swing)**2
        return side*(.023+outside)-heel_centre+roll[:,0]


def pitch_segment(pose, joint, end, angle):
    """Adjust only sagittal pitch, retaining the captured turn and side bend."""
    ray = pose.xyz[end]-pose.xyz[joint]
    pose.orient(joint, turn(X, angle-np.arctan2(ray[2], ray[1])) @ pose.basis[joint])


def carry_torso(rig, pose, pitch, mean_pitch, armed):
    # Setting only the shoulder-to-hip line folds a long neck forward. Fit the
    # rib cage and neck separately on the shipping bones and leave the face level.
    enforcer = rig.role == "enforcer"
    chest = rig.chest
    neck = rig.asset.names["Neck"]
    movement = .65*(pitch-mean_pitch)
    pitch_segment(pose, rig.spine, chest, np.deg2rad(5.5)+movement)
    pitch_segment(pose, chest, neck, np.deg2rad(2. if enforcer else 3.)+movement)
    pitch_segment(pose, neck, rig.head, np.deg2rad(7. if enforcer else 10.)+.35*movement)
    if armed:
        return
    # The Enforcer's carbine idle retracts his shoulders. His coat can sit
    # square while his arms hang on either side, without craning his neck.
    if enforcer:
        for side, sign in (("Left", 1.), ("Right", -1.)):
            collar = rig.asset.names[side+"Shoulder"]
            pose.orient(collar, turn(Y,-sign*.19) @ pose.basis[collar])
