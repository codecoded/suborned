"""Opaque folded myrtle blades and wax flowers for the two café boxes."""
import math
import random

import numpy as np
from layout import uv


def twig(part, base, tip):
    axis = np.asarray(tip)-base
    side = np.cross(axis,[0.,0.,1.])
    side /= np.linalg.norm(side)
    other = np.cross(axis,side)
    other /= np.linalg.norm(other)
    rim = [math.cos(i*math.tau/3)*side+math.sin(i*math.tau/3)*other for i in range(3)]
    for i,a in enumerate(rim):
        b = rim[(i+1)%3]
        part.face([base+.006*a,base+.006*b,tip+.002*b,tip+.002*a],
                  uv=[uv("stem",u,v) for u,v in ((0,1),(1,1),(1,0),(0,0))],outward=a)


def blade(part, base, angle, length, width, lift, name):
    aim = np.array([math.cos(angle),0.,math.sin(angle)])*length
    across = np.array([-math.sin(angle),0.,math.cos(angle)])*width
    up = np.array([0.,1.,0.])
    root = np.asarray(base)
    ridge = root+.48*aim+up*(length*lift*.61+.010)
    tip = root+aim+up*(length*lift)
    mid = root+.45*aim+up*(length*lift*.56)
    shoulder = root+.74*aim+up*(length*lift*.77)
    corners = [root,mid-across,shoulder-.68*across,tip,shoulder+.68*across,mid+across]
    st = [(0.,.5),(.45,1.),(.74,.85),(1.,.5),(.74,.15),(.45,0.)]
    for i in range(6):
        j=(i+1)%6
        part.face([ridge,corners[i],corners[j]],1,[uv(name,.48,.5),uv(name,*st[i]),uv(name,*st[j])],
                  outward=(0.,1.,0.))
    # The folded top and flatter underside catch light differently. Both have a physical outline.
    part.face(corners,2,[uv(name,*p) for p in st],outward=(0.,-1.,0.))


def plant(part, rect, index):
    x,z,w,d = rect
    rng = random.Random(3609+index)
    stations = round(d/.49)
    for station in range(stations):
        root = np.array([x+w/2+rng.uniform(-.065,.065),.611,z+d*(station+.5)/stations])
        turn = station*2.4
        for j in range(3):
            theta = turn+j*math.tau/3+rng.uniform(-.25,.25)
            growth = np.array([math.cos(theta)*.143,rng.uniform(.23,.39),math.sin(theta)*.18])
            tip = root+growth
            twig(part,root,tip)
            for k, height in enumerate((.27,.55,.83)):
                for sign in (-1.,1.):
                    angle = theta+sign*(.66+.10*k)
                    length = rng.uniform(.16,.21)*(1.-.11*k)
                    name = "new_leaf" if k==2 and (j+station)%3==0 else "myrtle"
                    blade(part,root+growth*height,angle,length,length*.245,rng.uniform(.17,.61),name)
            # Low spreading growth shades the earth between the taller flowering shoots.
            base = root+np.array([.05*math.cos(theta),.026,.08*math.sin(theta)])
            for k in range(4):
                angle = theta-.97+k*.61
                length = rng.uniform(.165,.235)
                blade(part,base,angle,length,length*.24,rng.uniform(.12,.48),"myrtle")
            if (station+2*j)%4==0:
                for petal in range(5):
                    blade(part,tip,theta+petal*math.tau/5,.036,.011,.27,"petal")
