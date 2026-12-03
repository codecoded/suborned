"""Rebuild the three Harbour street machines in metres, front toward +Z. Both tiers share one finish."""
import math
from pathlib import Path
import sys

from atlas import GAME, SLOTS, uv
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"shopfit"))
from geometry import casing, disk, Part, FinishMesh, write_glb


class Machine(Part):
    turn=FinishMesh.turn

    def face(self,points,finish,texcoords=None,outward=None,signal=0,normals=None):
        if texcoords is None:
            # Box projection to a swatch of actual enamel, rubber or brushed steel.
            a,b,c=points[:3]
            ab=[b[i]-a[i] for i in range(3)]; ac=[c[i]-a[i] for i in range(3)]
            normal=[ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0]]
            axes=[i for i in range(3) if i!=max(range(3),key=lambda j:abs(normal[j]))]
            bounds=[(min(p[i] for p in points),max(p[i] for p in points)) for i in axes]
            texcoords=[tuple((p[i]-lo)/max(.0001,hi-lo) for i,(lo,hi) in zip(axes,bounds)) for p in points]
        stock="opal" if finish=="timber" else finish
        super().face(points,SLOTS.index(stock),[uv(finish,u,v) for u,v in texcoords],outward,signal,normals)

    def panel(self,x,y,z,w,h,name,lean=0.,glazed=False):
        # Physical sloping front, bottom projects towards the reader.
        self.face([(x-w/2,y-h/2,z+lean),(x+w/2,y-h/2,z+lean),
                   (x+w/2,y+h/2,z-lean),(x-w/2,y+h/2,z-lean)],
                  name,[(0,1),(1,1),(1,0),(0,0)],outward=(0,0,1),signal=int(glazed))

    def recess(self,x,y,z,w,h,back,name):
        """Drawn metal lip and a real dark return with its receiver behind it."""
        rings=[]
        for scale,depth in ((1.,-.016),(1.,0.),(.85,.008),(.80,-back)):
            rings.append([(x+w*scale*u,y+h*scale*v,z+depth) for u,v in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]])
        for a,b,finish in zip(rings,rings[1:],("nickel","nickel","rubber")):
            for i in range(4):
                j=(i+1)%4
                self.face([a[i],a[j],b[j],b[i]],finish)
        self.face(rings[-1],name,[(0,1),(1,1),(1,0),(0,0)],outward=(0,0,1))


def soda_rack(p,near):
    p.panel(-.099,1.032,.166,.715,.91,"rubber")
    for row in range(3):
        y=.591+row*.306
        p.box((-.102,y,.254),(.70,.019,.18),"nickel")
        for j in range(4):
            x=-.350+j*.162
            tint=("bottle","cherry","ochre","ink")[(row+j)%4]
            profile=[(.043,.012,tint),(.049,.031,tint),(.049,.075,"ivory"),(.049,.142,tint),
                     (.046,.170,tint),(.028,.203,tint),(.019,.213,tint),(.019,.251,"nickel"),
                     (.025,.257,"ochre"),(0.,.257,"ochre")]
            if not near:
                # Keep the label band, shoulders and crown at their original heights.
                profile=[profile[i] for i in (0,2,3,4,6,7,9)]
            facets=8 if near else 4
            p.turn(x,.255,[(r,y+h,finish) for r,h,finish in profile],facets)
            # The label follows the two front facets. A flat card floats in
            # front of the squarer bottle shoulders when seen from the side.
            for left,right in ((-.027,0.),(0.,.027)):
                corners=[(left,-.0285),(right,-.0285),(right,.0285),(left,.0285)]
                p.face([(x+dx,y+.109+dy,.255+.049-abs(dx)*math.tan(math.pi/facets)+.001) for dx,dy in corners],
                       "sunpop",[(.5+dx/.054,.5-dy/.057) for dx,dy in corners],outward=(0,0,1))


def cabinet(p,press,near):
    n=4 if near else 2
    coat="ink" if press else "cherry"
    w=1.06 if press else 1.12
    # The rear shell is inset for the whole height of the open serving well.
    casing(p,0,-.105,w,.53,.113,[(.015,-.033,"rubber"),(.090,0,"nickel"),(.13,0,coat),
        (1.55,0,coat)],n)
    # The lip projects beyond the front wall so the pick-up throat has visible depth.
    casing(p,0,0,w,.74,.102,[(.015,-.035,"rubber"),(.093,-.008,"nickel"),(.13,0,coat),
        (.55,0,coat),(.576,-.02,"nickel")],n)
    p.recess(0,.328,.443,.61,.22,.059,"rubber")
    if press:
        p.box((0,.298,.396),(.448,.07,.032),"ivory")
        for y in (.28,.30,.32):
            p.panel(0,y,.414,.438,.006,"rubber")
    top=1.88 if press else 1.99
    casing(p,0,0,w,.75,.14,[(1.51,-.012,"nickel"),(1.54,.002,coat),
        (1.59,.007,"ivory"),(top-.15,.004,"ivory"),(top-.077,-.013,"ivory"),
        (top-.027,-.069,"ivory"),(top,-.145,"ivory")],n)
    p.panel(0,(1.61+top-.09)/2,.384,w-.29,top-.09-1.61,"daily" if press else "sunpop")
    for side in (-1,1):
        p.box((side*(w/2-.048),1.045,.201),(.084,.934,.203),coat if press else "ivory")
    if press:
        # A sloping glazed reader and raised nickel rim sit proud of the blue housing.
        for width,height,depth,slot in ((.90,.89,.305,"nickel"),(.866,.855,.312,"rubber"),(.803,.788,.318,"paper")):
            p.panel(0,1.064,depth,width,height,slot,.075,glazed=slot=="paper")
        for side in (-1,1):
            p.face([(side*.45,.619,.380),(side*.45,.619,.16),(side*.45,1.509,.16),(side*.45,1.509,.23)],
                   "ink",outward=(side,0,0))
    else:
        p.box((.381,1.04,.263),(.197,.93,.195),"ivory")
        p.panel(.382,1.07,.364,.157,.72,"coin")
        disk(p,.381,1.345,.372,.042,"nickel",1,10 if near else 6)
        soda_rack(p,near)
    for side in (-1,1):
        for j in range(4):
            x=side*(w/2+.001);y=.73+.036*j
            p.face([(x,y,-.23),(x,y,-.02),(x,y+.01,-.02),(x,y+.01,-.23)],"rubber",outward=(side,0,0))


def newsstand(p,near):
    n=5 if near else 2
    casing(p,0,0,3.00,1.45,.38,[(.014,-.06,"rubber"),(.105,-.012,"nickel"),(.170,0,"ink"),
        (.883,0,"nickel"),(.915,.021,"ink"),(.951,.055,"nickel"),(1.006,.052,"ivory")],n)
    # Open counter and a sheltered workroom. The rear wall and end posts carry the swept canopy.
    casing(p,0,-.55,2.76,.33,.11,[(.982,0,"timber"),(2.17,0,"timber")],n)
    for end in (-1,1):
        for z in (-.45,.42):
            p.turn(end*1.32,z,[(.044,1.0,"nickel"),(.044,2.17,"nickel")],8 if near else 5)
    for x,stock in ((-.91,"flight"),(-.60,"science"),(.64,"revue"),(.95,"paper")):
        p.panel(x,1.64,-.29,.275,.36,stock,.04)
    for side in (-1,1):
        p.box((side*.79,1.45,-.29),(.69,.033,.22),"timber")
    p.panel(0,1.75,-.384,.57,.17,"daily")
    for row in range(2):
        for j in range(5):
            x=(j-2)*.365
            y=1.198+row*.275;z=.485-row*.22
            p.panel(x,y,z,.337,.357,("revue","paper","flight","science")[(j+row)%4],.062)
        p.box((0,y-.169,z+.064),(5*.365+.06,.028,.038),"nickel")
    for side in (-1,1):
        if near:
            for j in range(3):
                p.box((side*.998,1.019+j*.018,.35),(.232,.016,.32),"ivory")
        else:
            p.box((side*.998,1.037,.35),(.232,.052,.32),"ivory")
    casing(p,0,0,3.32,1.84,.58,[(2.12,-.074,"rubber"),(2.146,0,"nickel"),(2.195,.026,"ivory"),
        (2.276,.015,"ivory"),(2.333,-.078,"ivory"),(2.356,-.17,"ivory")],n)
    # Broad tapered advertising fin is a silhouette cut from enamelled plate.
    profile=[(-1.16,2.34),(-1.28,2.60),(-1.34,2.83),(-1.22,2.88),(-.91,2.89),
             (-.31,2.82),(.48,2.64),(1.27,2.43),(1.27,2.36)]
    for side in (-1,1):
        p.face([(x,y,.08*side-.26) for x,y in profile],"ochre",outward=(0,0,side))
    for i,(x,y) in enumerate(profile):
        u,v=profile[(i+1)%len(profile)]
        p.face([(x,y,-.34),(u,v,-.34),(u,v,-.18),(x,y,-.18)],"nickel",outward=(v-y,x-u,0))
    # Rising sun and twin speed lines on each face of the streamliner fin.
    for side in (-1,1):
        z=-.26+side*.081
        disk(p,-1.01,2.63,z,.126,"ivory",side,16 if near else 10)
        disk(p,-1.01,2.63,z+side*.0015,.071,"cherry",side,12 if near else 8)
        for y,length in ((2.59,1.34),(2.65,1.09)):
            p.face([(-.875,y+.019,z),(-.875+length,y+.01,z),(-.875+length,y,z),(-.875,y-.004,z)],
                   "ivory",outward=(0,0,side))
    p.box((0,.66,.733),(1.01,.302,.02),"nickel")
    p.panel(0,.66,.745,.966,.267,"daily")
    for x in (-.95,0,.95):
        p.turn(x,.59,[(0.,2.109,"opal"),(.078,2.109,"nickel"),(.092,2.132,"nickel")],8 if near else 5)


if __name__=="__main__":
    pieces=[]
    for name in ("Newsstand","Sunpop","Atlas"):
        for near in (True,False):
            mesh=Machine(name+("Near" if near else "Play"))
            if name=="Newsstand": newsstand(mesh,near)
            else: cabinet(mesh,name=="Atlas",near)
            pieces.append(mesh)
            print(mesh.name,len(mesh.indices)//3,'triangles')
    from occlusion import bake
    bake(pieces,GAME)
    write_glb(GAME/'street_machines.glb',pieces)
