"""Build one opaque near/far assembly per frontage from the shared municipal hardware kit."""
import json
import math
from pathlib import Path
import sys

from atlas import RECORDS, TABLETS, uv

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from roadkit.mesh import Part, unit, write_glb


class Assembly(Part):
    def __init__(self, name, far):
        super().__init__(name)
        self.far=far
        self.mount=(0,0,0,1)

    def skin(self, pts, mat, tex=None, outward=None, normals=None):
        if tex is None:
            # A return and a broad panel cut the same stock at the same scale.
            a,b,c=pts[:3]
            u=[b[i]-a[i] for i in range(3)]
            v=[c[i]-a[i] for i in range(3)]
            n=outward or (u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
            axis=max(range(3),key=lambda i:abs(n[i]))
            st=[((p[2] if axis==0 else p[0]),(p[2] if axis==1 else -p[1])) for p in pts]
            centre=[(min(v[i] for v in st)+max(v[i] for v in st))/2 for i in (0,1)]
            span=max(.72,max(abs(v[i]-centre[i])*2.1 for v in st for i in (0,1)))
            tex=[(.5+(u-centre[0])/span,.5+(v-centre[1])/span) for u,v in st]
        slot=3 if mat=="opal" else 4 if mat=="closed" else 1 if mat in ("bronze","brass","oxide","seal","letters","waybills","department") else 0
        if mat=="directory": slot=2
        x,y,z,s=self.mount
        xyz=[(x+s*a,y+s*b,z+s*c) for a,b,c in pts]
        self.face(xyz,slot,[uv(mat,*t) for t in tex],outward,normals=normals)


def faceplate(p,x,y,z,w,h,mat,r=.034,depth=.045,trim="brass"):
    """Chamfered edges, a real raised rim and recessed print. The wall closes the back."""
    def ring(inset,level):
        a,b=w/2-inset,h/2-inset
        c=min(r,a*.35,b*.35)
        return [(x+u,y+v,z+level) for u,v in
                [(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]]
    inset=min(.024,w*.07,h*.095)
    rows=[(inset*.33,-.003,"oxide"),(0,depth*.62,trim),(inset*.38,depth,trim),
          (inset,depth,"oxide"),(inset*1.15,depth*.86,mat)]
    if p.far or min(w,h)<.14: rows=[(0,0,"bronze"),(inset,depth,mat)]
    rings=[ring(a,b) for a,b,_ in rows]
    for lower,upper,(_,_,metal) in zip(rings,rings[1:],rows):
        for i,left in enumerate(lower):
            j=(i+1)%len(lower)
            p.skin([left,lower[j],upper[j],upper[i]],metal)
    front=rings[-1]
    iw=w-rows[-1][0]*2;ih=h-rows[-1][0]*2
    p.skin(front,mat,[(.5+(a-x)/iw,.5-(b-y)/ih) for a,b,_ in front],(0,0,1))


def turned(p,x,z,rows,segments):
    for (y,r,mat),(yy,rr,_) in zip(rows,rows[1:]):
        for i in range(segments):
            a,b=math.tau*i/segments,math.tau*(i+1)/segments
            corners=[(a,y,r,i/segments,1),(b,y,r,(i+1)/segments,1),
                     (b,yy,rr,(i+1)/segments,0),(a,yy,rr,i/segments,0)]
            if r==0:corners=corners[1:]
            if rr==0:corners=corners[:3]
            pos=[(x+v*math.cos(t),h,z+v*math.sin(t)) for t,h,v,_,_ in corners]
            normals=[unit(((yy-y)*math.cos(t),r-rr,(yy-y)*math.sin(t))) for t,*_ in corners]
            p.skin(pos,mat,[(u,v) for *_,u,v in corners],normals[0],normals)


def strap(p,path,width,depth,mat):
    """A bent, flat cast guard. Four faces per span retain a readable silhouette."""
    sections=[]
    for i,(x,y,z) in enumerate(path):
        a,b=path[max(0,i-1)],path[min(i+1,len(path)-1)]
        nx,ny,_=unit((b[1]-a[1],a[0]-b[0],0))
        sections.append([(x+s*width*nx*.5,y+s*width*ny*.5,z+t*depth*.5)
                         for s,t in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    for a,b in zip(sections,sections[1:]):
        for k in range(4):
            k1=(k+1)%4
            p.skin([a[k],b[k],b[k1],a[k1]],mat)
    p.skin(sections[0],mat)
    p.skin(sections[-1][::-1],mat)


def lantern(p):
    # Wall escutcheon, index fins, and a ribbed glass vessel held clear on bronze saddles.
    faceplate(p,0,0,0,.34,1.08,"bronze",.063,.067)
    for i in (-1,0,1):
        length=1.49-abs(i)*.17
        # The three pressed reeds catch narrow highlights across their convex faces.
        x=i*.082
        section=[(-.030,.065),(-.030,.091),(-.019,.112),(0,.121),(.019,.112),(.030,.091),(.030,.065)]
        ends=[(-length*.5,.57),(-length*.5+.028,1),(length*.5-.028,1),(length*.5,.57)]
        if p.far:
            section=section[::3]
            ends=[(-length*.5,1),(length*.5,1)]
        rings=[[(x+a*width,y,z) for a,z in section] for y,width in ends]
        for lower,upper in zip(rings,rings[1:]):
            for k in range(len(section)-1):
                p.skin([lower[k],lower[k+1],upper[k+1],upper[k]],"brass")
        p.skin(rings[-1],"brass",outward=(0,1,0))
        p.skin(rings[0],"bronze",outward=(0,-1,0))
    rows=[(-.45,0,"oxide"),(-.45,.105,"bronze"),(-.396,.155,"brass"),
          (-.345,.148,"oxide"),(-.318,.133,"brass"),(-.286,.138,"opal"),
          (.22,.152,"opal"),(.30,.138,"brass"),(.325,.158,"bronze"),
          (.403,.158,"brass"),(.425,.118,"bronze"),(.45,.096,"brass"),(.45,0,"brass")]
    if p.far:
        rows=[(-.44,.085,"bronze"),(-.31,.143,"opal"),(.29,.147,"brass"),
              (.40,.156,"bronze"),(.447,.09,"brass"),(.447,0,"brass")]
    turned(p,0,.218,rows,8 if p.far else 14)
    if not p.far:
        # The backplate touches the shoulders of two brass brackets.
        for y in (-.38,.355):
            faceplate(p,0,y,.08,.20,.11,"bronze",.022,.125)
        for side in [-1,1]:
            strap(p,[(side*.086,-.36,.293),(side*.113,-.205,.315),(side*.14,-.147,.316),
                     (side*.184,-.087,.301),(side*.203,-.047,.277),(side*.201,-.014,.253),
                     (side*.175,.032,.224)],.026,.027,"brass")


def bulkhead(p):
    faceplate(p,0,0,0,.66,.285,"oxide",.070,.078)
    # Three nested pressed shells: the opal projects in front of its gasket and the hood shades it.
    faceplate(p,0,0,.070,.585,.213,"opal",.065,.078,"bronze")
    for x in (-.183,.183):
        strap(p,[(x,-.113,.087),(x,-.09,.164),(x,.069,.174),(x,.122,.092)],.028,.026,"brass")
    strap(p,[(-.29,.095,.144),(.29,.095,.144)],.046,.185,"bronze")


def directory(p):
    faceplate(p,0,0,0,.90,1.065,"oxide",.035,.083)
    faceplate(p,0,.090,.076,.798,.738,"directory",.015,.023,"bronze")
    faceplate(p,0,-.377,.077,.76,.157,"closed",.016,.027)
    faceplate(p,0,.543,.007,.48,.126,"bronze",.047,.049)
    faceplate(p,0,.576,.042,.192,.176,"seal",.067,.034)
    if not p.far:
        for y in [-.277,.271]:faceplate(p,-.419,y,.073,.036,.114,"brass",.010,.026)
        faceplate(p,.407,.016,.084,.045,.093,"brass",.013,.033)


def slot(p,print_name):
    faceplate(p,0,0,0,.822,.325,"bronze",.042,.044)
    faceplate(p,0,.030,.038,.736,.134,"shadow",.021,.019,"oxide")
    faceplate(p,0,-.094,.045,.70,.078,print_name,.010,.010,"bronze")
    # Folded rain hood and two closed ends. The actual mouth stays open underneath it.
    profile=[(.035,.158),(.080,.157),(.149,.119),(.159,.091),(.143,.083),(.075,.125),(.035,.125)]
    for i,(a,b) in enumerate(zip(profile,profile[1:])):
        p.skin([(-.382,a[1],a[0]),(.382,a[1],a[0]),(.382,b[1],b[0]),(-.382,b[1],b[0])],
               "brass" if i in (1,2) else "oxide",outward=(0,1 if i<3 else -1,1 if i<4 else -1))
    for sign in [-1,1]:
        p.skin([(sign*.382,y,z) for z,y in [profile[0],profile[1],profile[2],profile[3],profile[4],profile[6]]],
               "bronze",outward=(sign,0,0))


def make(name, fixtures, far):
    p=Assembly(name+("Far" if far else "Near"),far)
    for design,x,y,z,size,*_ in fixtures:
        p.mount=(x,y,z,size)
        if design=="lantern":lantern(p)
        elif design=="bulkhead":bulkhead(p)
        elif design=="directory":directory(p)
        elif design in ("letter_slot","waybill_slot"):slot(p,"letters" if design=="letter_slot" else "waybills")
        elif design=="address":faceplate(p,0,0,0,.72,1.03,"address",.065,.067)
        elif design=="department":faceplate(p,0,0,0,.76,.315,"department",.047,.052)
        elif design in TABLETS:faceplate(p,0,0,0,1.08,.36,design,.044,.051)
        else: raise ValueError(design)
    return p


if __name__=="__main__":
    layout=json.loads((RECORDS/"entrance_fittings.json").read_text())
    parts=[make(site["part"],site["fixtures"],far) for site in layout.values() for far in (False,True)]
    write_glb(RECORDS/"entrance_fittings.glb",parts)
    for p in parts:print(p.name,len(p.indices)//3,"triangles")
