"""Place Harbour's foot wear, drainage deposits and handling marks on the surveyed plan."""
import numpy as np

from wear_transfers import PrintBed


def corners(rect):
    x,z,w,d=rect
    return np.array([(x,z),(x+w,z),(x+w,z+d),(x,z+d)],dtype=float)


def perimeter(points, spacing, rng):
    """Irregular stations around an actual boundary, with tangent and outward direction."""
    points=np.asarray(points,dtype=float)
    ends=np.roll(points,-1,axis=0)
    deltas=ends-points
    lengths=np.linalg.norm(deltas,axis=1)
    stations=np.cumsum(lengths)
    orientation=np.sign(np.sum(points[:,0]*ends[:,1]-points[:,1]*ends[:,0]))
    at=rng.uniform(.12,.78)*spacing
    while at<stations[-1]:
        i=np.searchsorted(stations,at,side="right")
        forward=deltas[i]/lengths[i]
        start=stations[i]-lengths[i]
        pos=points[i]+forward*(at-start)
        outward=np.array([forward[1],-forward[0]])*orientation
        yield pos,forward,outward
        at+=rng.uniform(.55,1.60)*spacing


def kerb_silt(bed, layer, plots, rng):
    for rect in plots:
        x,z,w,d=rect
        if x+w<bed.xs[0]-3 or x>bed.xs[-1]+3 or z+d<bed.ys[0]-3 or z>bed.ys[-1]+3:
            continue
        for pos,forward,normal in perimeter(corners(rect),3.3,rng):
            bearing=np.arctan2(forward[1],forward[0])
            bed.stamp(layer,"silt",pos-normal*rng.uniform(.23,.50),
                      (rng.uniform(1.65,4.9),rng.uniform(.45,1.1)),bearing,rng.uniform(.39,.86))


def wheel_turn(bed, layer, controls, gauge=.63, load=1., contact=.10):
    """Offsets are measured across the tangent so both tyres keep their gauge in the bend."""
    a,b,c,d=np.asarray(controls,dtype=float)
    t=np.linspace(0.,1.,37)[:,None]
    points=(1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d
    tangent=3*((1-t)**2*(b-a)+2*(1-t)*t*(c-b)+t*t*(d-c))
    normal=tangent[:,[1,0]]*np.array([-1.,1.])/np.linalg.norm(tangent,axis=1)[:,None]
    along=t[:,0]
    for side in (-1,1):
        # The inside wheel drags hardest where a loaded trolley changes direction.
        shoulder=np.exp(-((along-(.55+.052*side))/(.25+.035*side))**2)
        pressure=np.sin(np.pi*along)**.57 * (.18+(.66-.16*side)*shoulder)
        bed.stroke(layer,points+side*gauge*.5*normal,contact*(.82 if side>0 else 1.1),pressure*load)


def foot_queue(bed, rubber, polish, points, width, rng):
    points=np.asarray(points,dtype=float)
    if polish is not None:
        bed.stroke(polish,points,width,np.full(len(points),.86))
    for a,b in zip(points,points[1:]):
        vec=b-a
        count=max(2,round(np.linalg.norm(vec)*1.05))
        facing=np.arctan2(vec[1],vec[0])
        for t in rng.uniform(.03,.97,count):
            at=a+t*vec+rng.normal(0.,(.36,.32))
            bed.stamp(rubber,"heel"+str(rng.integers(4)),at,
                      (rng.uniform(.27,.55),rng.uniform(.12,.25)),
                      facing+rng.uniform(-1.1,1.1),rng.uniform(.45,.93))


def chair_marks(bed, rubber, silt, tables):
    rng=np.random.default_rng(39517)
    for table in tables:
        centre=np.array([table["x"],table["z"]])
        for chair in table["chairs"]:
            at=np.array([chair["x"],chair["z"]])
            radial=at-centre
            bearing=np.arctan2(radial[1],radial[0])
            # Enamel pedestal chairs swing back from the table. Their scuffs follow that arc.
            if rng.random()<.85:
                bed.stamp(rubber,"heel"+str(rng.integers(4)),at+radial*.20,
                          (rng.uniform(.42,.83),rng.uniform(.14,.30)),bearing+rng.uniform(-.5,.5),.82)
        bed.stamp(silt,"silt",centre+(.08,.10),(.96,.60),rng.uniform(0.,np.pi),.47)


def wall_feet(bed, silt, plan):
    rng=np.random.default_rng(39535)
    for mass in plan["masses"]:
        x,z,w,d=mass["rect"]
        if x+w<bed.xs[0] or x>bed.xs[-1] or z+d<bed.ys[0] or z>bed.ys[-1]:
            continue
        outline=plan["cafe"]["outline"] if mass["id"]=="cafe" else corners(mass["rect"])
        for pos,direction,outward in perimeter(outline,2.85,rng):
            angle=np.arctan2(direction[1],direction[0])
            bed.stamp(silt,"silt",pos+outward*.24,(rng.uniform(1.55,3.95),rng.uniform(.63,1.25)),
                      angle,rng.uniform(.49,.84))


class CivicWear:
    def __init__(self,xs,zs,plan,office):
        bed=PrintBed(xs,zs)
        self.silt,self.rubber,self.salt,self.polish=(bed.layer() for _ in range(4))
        rng=np.random.default_rng(39501)
        kerb_silt(bed,self.silt,plan["paving"]["plots"],rng)
        wall_feet(bed,self.silt,plan)
        chair_marks(bed,self.rubber,self.silt,plan["cafeTables"])
        # Irrigation washes fines out under the planters built into this version of the street.
        for planter in plan["paving"]["planters"]:
            for pos,along,out in perimeter(corners(planter["rect"]),2.15,rng):
                angle=np.arctan2(along[1],along[0])
                bed.stamp(self.silt,"silt",pos+out*rng.uniform(.14,.42),
                          (rng.uniform(1.3,3.5),rng.uniform(.57,1.25)),angle,rng.uniform(.69,.98))
        fountain=np.asarray(office["fountain"])
        for angle in (-2.91,-1.77,-1.43,-.36,.80,1.12,2.07):
            out=np.array([np.cos(angle),np.sin(angle)])
            bed.stamp(self.salt,"salt",fountain+out*4.28,(2.13,.71),angle+np.pi*.5,.79)
        # Two drain aprons. The tails point back along the paving towards their catchment.
        x,z,w,d=office["plots"]["square"]
        inlet=np.array([x+.22*w+2.76*.5,z+d-.37])
        for dx,dz,length,width,angle in [(-.92,-.32,2.85,1.32,.26),(.88,-.14,2.45,.92,-.19)]:
            bed.stamp(self.silt,"silt",inlet+(dx,dz),(length,width),angle,.98)
        bed.stamp(self.salt,"salt",inlet+(.18,-.39),(2.17,.69),-.10,.63)
        cafe=plan["cafe"]
        door=np.array([cafe["doorX"],cafe["doorZ"]])
        foot_queue(bed,self.rubber,self.polish,[door+(.10,0),door+(1.65,.17),door+(4.5,1.1)],1.04,rng)
        for flight_group in plan["terraces"]:
            for f in flight_group["flights"]:
                centre=np.array([f["at"],f["foot"]] if f["crossX"] else [f["foot"],f["at"]])
                cross=np.array([1.,0.] if f["crossX"] else [0.,1.])
                out=cross[::-1]*f["sign"]
                angle=np.arctan2(out[1],out[0])
                for side in (-1,1):
                    cheek=centre+cross*side*(f["span"]*.5-.21)
                    bed.stamp(self.silt,"silt",cheek+out*.19,(2.12,.85),angle,.86)
                foot_queue(bed,self.rubber,self.polish,[centre-out*.45,centre+out*.65,centre+out*2.4],1.18,rng)
        ticket=plan["ticketHall"]["rect"]
        x,z,w,d=ticket
        foot_queue(bed,self.rubber,self.polish,[(x+w*.43,z+d+.38),(x+w*.43-.35,z+d+2.6),
                                               (x+w*.63,z+d+4.7)],1.12,rng)
        dispatch=next(m["rect"] for m in plan["masses"] if m["id"]=="dispatch")
        x,z,w,d=dispatch
        end=x+w
        wheel_turn(bed,self.rubber,[(end-.12,z+4.18),(end+3.7,z+4.38),
                                   (end+3.0,z+6.3),(end+2.52,z+10.16)],load=1.)
        wheel_turn(bed,self.rubber,[(end+.02,z+4.84),(end+1.60,z+4.7),
                                   (end+2.25,z+2.4),(end+3.67,z+.19)],gauge=.70,load=.62)
        for shift in (-1.22,.13,1.45):
            bed.stamp(self.silt,"silt",(end+.67,z+.34+shift),(2.25,1.15),1.36,.90)
        bed.stamp(self.salt,"salt",(end+.98,z+.60),(2.74,1.12),1.47,.47)
        a=np.asarray(office["getaway"])
        foot_queue(bed,self.rubber,self.polish,[a+(.3,-.48),a+(.76,-1.70)],.72,rng)
        # Heel polish leads off each tactile pad into the receiving pavement.
        for x,z in plan.get("tactileLandings",office["crossings"]):
            into=-1 if x==office["plots"]["square"][0]+office["plots"]["square"][2] else 1
            foot_queue(bed,self.rubber,self.polish,[(x+.56*into,z-.45),(x+1.55*into,z-.28),
                      (x+2.4*into,z+.12)],.72,rng)

    def apply(self,s,rows):
        ink=self.rubber[rows]
        grit=self.silt[rows]
        chalk=self.salt[rows]
        path=self.polish[rows]
        # Dust lodges in the mortar. Foot traffic burnishes the raised stone faces.
        joint=np.clip(-s.height/.005,0.,1.)
        protected=1.-.83*s.metal
        deposit=np.clip(grit*(.88+.31*joint)*(1.-.53*path),0.,1.)*protected
        rub=ink*(1.-.49*joint)*protected
        lime=chalk*protected
        def tint(weight, colour):
            s.colour+=(np.asarray(colour)-s.colour)*weight[...,None]
        tint(deposit*.87,(65.,57.,46.))
        tint(rub*.86,(44.,42.,39.))
        tint(lime*.74,(222.,212.,185.))
        polish=path*(1.-joint)*protected
        s.rough-=.057*polish
        s.rough+=(.83-s.rough)*deposit
        s.rough+=(.57-s.rough)*rub
        s.rough+=(.79-s.rough)*lime
        s.seal*=1.-np.maximum.reduce((.89*deposit,.52*rub,.72*lime))


def district_wear(bed,region,plan,places):
    """Three dry concourses get different traffic. Tidal receives pale mineral and salt."""
    wear=bed.layer()
    rng=np.random.default_rng({"boulevard":1711,"crown":1712,"sunset":1713,"park":1714}[region])
    if region=="sunset":
        for pool in plan["paving"]["poolEdges"]:
            for pos,along,out in perimeter(pool,4.85,rng):
                angle=np.arctan2(along[1],along[0])
                bed.stamp(wear,"salt",pos+out*rng.uniform(1.18,1.59),
                          (rng.uniform(.70,1.64),rng.uniform(.28,.64)),angle,rng.uniform(.28,.53))
        return wear
    kerb_silt(bed,wear,plan["paving"]["plots"],rng)
    wall_feet(bed,wear,plan)
    if region=="boulevard":
        centre=np.array(places["Listening court"])
        for angle in (.17,.56,1.28,2.35,3.34,3.64,4.52,5.27):
            along=np.array([np.cos(angle),np.sin(angle)])
            bed.stamp(wear,"silt",centre+along*6.64,(2.2,.98),angle+np.pi/2,.71)
        foot_queue(bed,wear,None,[centre+(0.,12.4),centre+(.18,8.1),centre+(2.2,5.5)],.95,rng)
    elif region=="crown":
        centre=np.array(plan["paving"]["clockArc"])
        for radius in (16.0,30.75):
            for angle in rng.uniform(0,np.pi*2,37):
                radial=np.array([np.cos(angle),np.sin(angle)])
                bed.stamp(wear,"silt",centre+radial*radius,(rng.uniform(1.6,3.6),.84),angle+np.pi/2,.74)
    else:
        at=np.array(places["Ticket window"])
        wheel_turn(bed,wear,[at+(-.4,-.4),at+(-4.0,-.3),at+(-5.5,2.0),at+(-7.8,2.3)],load=1.)
        for d in (1.5,3.7):
            bed.stamp(wear,"silt",at+(-.65,d),(2.95,1.12),1.64,.85)
        foot_queue(bed,wear,None,[at+(-.7,.15),at+(-2.2,1.48),at+(-4.5,1.25)],1.04,rng)
    return wear
