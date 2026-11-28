extends RefCounted

const Builder = preload("res://court_builder.gd")


static func capsule(radius: float, run: float, y: float, cx: float, cz: float):
    var result = []
    for end in 2:
        var sign_z = 1. if end == 0 else -1.
        for i in 15:
            var a = (end + float(i)/14.) * PI
            result.append(Vector3(cx+radius*cos(a),y,cz+sign_z*run+radius*sin(a)))
        var side = -1. if end == 0 else 1.
        for i in range(1,5):
            result.append(Vector3(cx+side*radius,y,cz+sign_z*run*(1.-2.*i/5.)))
    return result


static func band(b,low,high,material):
    for i in low.size():
        var j = (i+1)%low.size()
        b.sheet(low[i],high[i],high[j],low[j],material)


static func lid(b,contour,y,x,z,material):
    var centre = Vector3(x,y,z)
    for i in contour.size():
        var j = (i+1)%contour.size()
        b.sheet(contour[i],centre,contour[j],contour[j],material)


# Rounded observation ends and a double clerestory belong to the postal sorting hall.
static func lantern(b,cx,cz,y,scale = 1.,garden = false):
    var run = 1.38*scale
    var profiles = [[1.12,0.],[1.16,.105],[1.08,.20],[1.08,.33],[1.01,.37],[.98,.77],[.80,1.02],[.55,1.20],[.30,1.30],[.055,1.34]]
    var glass = "nurseryglass" if garden else "roofglass"
    var finishes = ["iron","zincrim","enamel","zincrim",glass,glass,glass,glass,glass]
    var rings = []
    for p in profiles:
        rings.append(capsule(p[0]*scale,run,y+p[1]*scale,cx,cz))
    for i in finishes.size():
        band(b,rings[i],rings[i+1],finishes[i])
    lid(b,rings[-1],y+1.34*scale,cx,cz,"zincrim")
    for i in [0,4,7,10,14,15,16,17,18,19,23,26,29,33,34,35,36,37]:
        for tier in range(4,9):
            b.beam(rings[tier][i],rings[tier+1][i],.024*scale,"zincrim",5)


static func cowl(b,at: Vector3,radius: float,height: float):
    var profile = [[.83,0.],[.86,.12],[.52,.18],[.48,.52],[.84,.57],[1.,.62],[.94,.74],[.63,.92],[.28,1.]]
    var mats = ["iron","zincrim","enamel","shadow","zincrim","enamel","roofcap","roofcap"]
    var rings = []
    for p in profile:
        var ring = []
        for i in 24:
            var a = TAU*i/24.
            ring.append(at+Vector3(radius*p[0]*cos(a),height*p[1],radius*p[0]*sin(a)))
        rings.append(ring)
    for i in mats.size():
        band(b,rings[i],rings[i+1],mats[i])
    lid(b,rings[-1],at.y+height,at.x,at.z,"zincrim")


static func install(yard):
    var group = yard.group("Meridian sorting hall roof",Vector3(-21.55,10.653,-5.04))
    var b = Builder.new(group,yard.mats)
    lantern(b,0.,0.,0.)
    # Lagged duct and flanged joints run to the rain-capped pressure fan on its own plinth.
    var fan = Vector3(-4.87,.16,-.26)
    b.box(fan-Vector3.UP*.08,Vector3(1.85,.16,1.96),"iron")
    cowl(b,fan,.84,1.04)
    var route = [Vector3(-1.14,.22,.68),Vector3(-1.62,.22,.68),Vector3(-1.83,.22,.49),
        Vector3(-3.95,.22,.49),Vector3(-4.24,.22,.17),Vector3(-4.87,.22,.17)]
    for i in route.size()-1:
        b.beam(route[i],route[i+1],.153,"zincrim",12)
    for x in [-2.02,-3.05,-3.81]:
        b.beam(Vector3(x-.035,.22,.49),Vector3(x+.035,.22,.49),.171,"iron",12)
        b.box(Vector3(x,.044,.49),Vector3(.135,.088,.42),"iron")
    var hatch = Vector3(-8.43,0.,-1.01)
    b.box(hatch+Vector3.UP*.12,Vector3(1.32,.24,1.86),"iron")
    b.box(hatch+Vector3.UP*.26,Vector3(1.40,.08,1.93),"roofcap")
    for x in [-.43,.43]:
        b.beam(hatch+Vector3(x,.29,-.50),hatch+Vector3(x,.35,-.50),.031,"zincrim",7)
    b.finish(["roofglass","roofcap","enamel","iron","zincrim"])
