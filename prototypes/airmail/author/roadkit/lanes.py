"""Round the lane paths on the Harbour plan. The same curves feed traffic and the wheel polish."""
import math

def norm(x,z):
    d=math.hypot(x,z)
    return x/d,z/d

def lane_loop(nodes):
    lines=[]
    for p,q in zip(nodes,nodes[1:]+nodes[:1]):
        dx,dz=norm(q[0]-p[0],q[1]-p[1])
        offset=2.8
        # Rocket Lane gives its quay-side strip to the tram. The two traffic
        # lanes shift south together; each turning curve meets the shifted lane.
        if p[1]==q[1]==12: offset=3.8 if dx>0 else .6
        lines.append(((p[0]-dz*offset,p[1]+dx*offset),(dx,dz)))
    corners=[]
    for i,(p,b) in enumerate(lines):
        q,a=lines[i-1]; det=a[0]*b[1]-a[1]*b[0]
        t=((p[0]-q[0])*b[1]-(p[1]-q[1])*b[0])/det
        corners.append((q[0]+t*a[0],q[1]+t*a[1]))
    points=[]
    for i,p in enumerate(corners):
        a=lines[i-1][1];b=lines[i][1]; r=5.15
        start=(p[0]-a[0]*r,p[1]-a[1]*r)
        centre=(start[0]+b[0]*r,start[1]+b[1]*r)
        angle=math.atan2(start[1]-centre[1],start[0]-centre[0])
        sign=1 if a[0]*b[1]-a[1]*b[0]>0 else -1
        for j in range(13):
            phi=angle+sign*j*math.pi/24
            points.append([round(centre[0]+r*math.cos(phi),3),round(centre[1]+r*math.sin(phi),3)])
    return points

def lane_data(roads,config):
    by_id={r['id']:r['path'] for r in roads}
    def junction(a,b):
        return next(p for p in by_id[a] if p in by_id[b])
    def circuit(names):
        return lane_loop([junction(names[i-1],name) for i,name in enumerate(names)])
    return {"routes":[{"name":"Fountain circuit","vehicles":10,"points":circuit(["rocket-lane","orbit-walk","garden-row","starline-street"])},
                      {"name":"Records circuit","vehicles":8,"points":circuit(["rocket-lane","apron-road","pylon-row","orbit-walk"])}],
            "junctions":[junction("rocket-lane","orbit-walk")],
            "tram":{"x":[-92.5,108.5],"z":config["stop"]["at"][1]+config["stop"]["railOffset"],"stops":[-85.5,config["stop"]["at"][0],101.5]}}
