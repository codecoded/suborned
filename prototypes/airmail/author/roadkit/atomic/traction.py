"""Option A from the Harbour traction studies. Dimensions fit the existing two-section vehicle.
Geometry is drawn in game axes (X across rails, Y up, Z along rail), then handed to Blender.
"""
import math

# Linear PBR base colours paired with the existing fleet shader's finish indices.
BONE=([.77,.635,.411],5)
CORAL=([.65,.158,.101],5)
NICKEL=([.55,.55,.46],2)
EDGE=([.12,.083,.057],0)
PETROL=([.036,.107,.103],5)
GRAPHITE=([.027,.038,.037],0)

class Piece:
    def __init__(self,name):
        self.name=name
        self.vertices=[]
        self.faces=[]
        self.finishes=[]
        self.shared={}

    def face(self,points,finish,out):
        ids=[]
        for raw in points:
            point=tuple(round(v,7) for v in raw)
            if point not in self.shared:
                self.shared[point]=len(self.vertices);self.vertices.append(point)
            ids.append(self.shared[point])
        a,b,c=points[:3];ab=[v-u for u,v in zip(a,b)];ac=[v-u for u,v in zip(a,c)]
        normal=(ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0])
        if sum(u*v for u,v in zip(normal,out))<0:ids.reverse()
        for i in range(1,len(ids)-1):
            tri=(ids[0],ids[i],ids[i+1])
            if len(set(tri))<3:continue
            self.faces.append(tri);self.finishes.append(finish)

def outline(width,inner,outer,steps):
    # The articulated end has a short return. The outer end follows the curve of the nose.
    pts=[]
    for end,centre,depth in [(1,outer-.86,.86),(-1,inner+.20,.20)]:
        for n in range(steps+1):
            a=math.pi*n/steps
            pts.append((end*width*math.cos(a),centre+end*depth*math.sin(a)))
    return pts

def rounded_shell(sign,lod):
    pieces=[]
    shell=Piece("Leading enamel fairing" if sign>0 else "Trailing enamel fairing")
    dense=lod=="Source";far=lod=="Far"
    count=28 if dense else 5 if far else 16
    nose=5.95 if sign>0 else 5.76
    rows=[(.084,.86,.39,BONE),(.103,.976,.27,BONE),(.163,1.073,.18,BONE),
          (.266,1.158,.11,BONE),(.403,1.213,.055,BONE),(.567,1.244,.024,BONE),
          (.684,1.251,.010,CORAL),(.770,1.250,.0,CORAL),(.876,1.253,.0,CORAL),(.925,1.229,.019,CORAL)]
    if far:rows=[rows[i] for i in [0,3,6,8,9]]
    def ring(row):
        h,w,t,_=row;result=[]
        for x,z in outline(w,.125+t*.54,nose-t,count):
            # The broad coral ribbon sweeps down over the two outer noses.
            front=max(0.,min(1.,(z-(nose-1.62))/1.60))
            joint=max(0.,min(1.,(.77-z)/.65))
            blend=max(0.,1.-abs(h-.684)/.20)
            yy=h-blend*(.36*front**1.55+.116*joint**1.7)
            result.append((x,yy,z*sign))
        return result
    rings=[ring(row) for row in rows]
    for j,(low,high) in enumerate(zip(rings,rings[1:])):
        for k,a in enumerate(low):
            n=(k+1)%len(low);b=low[n]
            mid=(a[2]+b[2])*.5*sign
            facing=((a[0]+b[0])*.5,(-.5 if j<2 else .06),sign*(max(0.,mid-(nose-.86))-max(0.,.325-mid)))
            shell.face([a,b,high[n],high[k]],rows[j][3],facing)
    for row,up in [(rings[0],-1),(rings[-1],1)]:
        centre=(0,row[0][1],(nose+.125)*.5*sign)
        for k,a in enumerate(row):shell.face([centre,a,row[(k+1)%len(row)]],PETROL if up<0 else CORAL,(0,up,0))
    pieces.append(shell)
    for side in [-1,1]:
        spear=Piece(("Near" if side>0 else "Offside")+" nickel spear")
        def trim(t,edge):
            z=.50+(nose-1.21)*t
            y=.367+.209*math.sin(t*math.pi*.91)-.027*t
            height=(.004+.018*math.sin(t*math.pi)**.63)
            w=1.213+max(-.034,min(.037,(y-.403)*.215))
            return (side*(w+.015+(0 if edge else .012)),y+edge*height,z*sign)
        seg=34 if dense else 4 if far else 16
        for i in range(seg):
            for edge in [-1,0]:
                a,b=i/seg,(i+1)/seg
                spear.face([trim(a,edge),trim(b,edge),trim(b,edge+1),trim(a,edge+1)],NICKEL,(side,0,0))
        pieces.append(spear)
        if far:continue
        hatch=Piece("Service hatch with captive fastener")
        centre_z=1.34;centre_y=.315;nodes=[]
        for angle0,sx,sy in [(0,1,1),(90,-1,1),(180,-1,-1),(270,1,-1)]:
            for k in range(5):
                a=math.radians(angle0+90*k/4)
                nodes.append((sx*.145+.036*math.cos(a),sy*.050+.036*math.sin(a)))
        def lid(u,v,outer):
            y=centre_y+v;w=1.158+(y-.266)*.40
            return (side*(w+.0065),y,(centre_z+u)*sign)
        for k,(u,v) in enumerate(nodes):
            q,r=nodes[(k+1)%len(nodes)]
            hatch.face([lid(u,v,1),lid(q,r,1),lid(q*.967,r*.933,0),lid(u*.967,v*.933,0)],EDGE,(side,0,0))
        if dense:
            cy=.325;cz=centre_z+.090
            for k in range(12):
                a=k*math.tau/12;b=(k+1)*math.tau/12
                hatch.face([lid(cz-centre_z,cy-centre_y,0),lid(cz-centre_z+.011*math.cos(a),cy-centre_y+.011*math.sin(a),0),lid(cz-centre_z+.011*math.cos(b),cy-centre_y+.011*math.sin(b),0)],NICKEL,(side,0,0))
        pieces.append(hatch)
    shoe=Piece("Recessed guide shoes and rail contacts")
    for z0 in [1.23,nose-1.16]:
        for sx in [-.7175,.7175]:
            if far:
                t=[(sx+a,.006+h,sign*(z0+b)) for h in [0,.14] for a,b in [(-.06,-.44),(.06,-.44),(.06,.44),(-.06,.44)]]
                for ids,direction in [([0,1,2,3],(0,-1,0)),([4,5,6,7],(0,1,0)),([0,1,5,4],(0,0,-sign)),([2,3,7,6],(0,0,sign)),([1,2,6,5],(1,0,0)),([0,3,7,4],(-1,0,0))]:
                    shoe.face([t[i] for i in ids],PETROL,direction)
                continue
            stations=[(.006,.048,.47),(.024,.068,.50),(.069,.135,.52),(.173,.165,.46)]
            sections=[]
            for h,w,length in stations:
                line=[]
                for k in range(12 if not far else 8):
                    a=k*math.tau/(12 if not far else 8)
                    rr=lambda v:math.copysign(abs(v)**.50,v)
                    line.append((sx+w*rr(math.cos(a)),h,sign*(z0+length*rr(math.sin(a)))))
                sections.append(line)
            for row,(a,b) in enumerate(zip(sections,sections[1:])):
                for k,p in enumerate(a):
                    q=(k+1)%len(a);toward=(p[0]-sx,.03,p[2]-sign*z0)
                    shoe.face([p,a[q],b[q],b[k]],NICKEL if row==0 else PETROL,toward)
            for ring,up in [(sections[0],-1),(sections[-1],1)]:
                for k,p in enumerate(ring):shoe.face([(sx,p[1],sign*z0),p,ring[(k+1)%len(ring)]],GRAPHITE,(0,up,0))
    pieces.append(shoe)
    return pieces

def assembly(lod):
    return rounded_shell(1,lod)+rounded_shell(-1,lod)

def add_to_fleet(lod,coords,faces,colours,slots,datum):
    for piece in assembly(lod):
        offset=len(coords)
        coords.extend((x,-z,y+datum) for x,y,z in piece.vertices)
        for tri,(rgb,slot) in zip(piece.faces,piece.finishes):
            faces.append([offset+i for i in tri]);colours.append(rgb);slots.append(slot)
