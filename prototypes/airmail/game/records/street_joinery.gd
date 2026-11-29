extends RefCounted

# Both fittings take their dimensions from the existing café wall and Records steps.
# Each fitting is one opaque surface. Children follow the same visibility as their host.
const FINISH = preload("res://records/joinery.gdshader")
enum { CANVAS, NICKEL, ENAMEL, OPAL, BRASS, SOFFIT }
var surface: SurfaceTool
var material := ShaderMaterial.new()

func _init():
    material.shader = FINISH

func begin():
    surface = SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(material)

func finish(parent, title):
    surface.index()
    var mesh := MeshInstance3D.new()
    mesh.name = title
    mesh.mesh = surface.commit()
    parent.add_child(mesh)

func quad(p, normals, u0, u1, v0, v1, slot):
    var uv = [Vector2(u0,v0), Vector2(u1,v0), Vector2(u1,v1), Vector2(u0,v1)]
    var front = (p[1]-p[0]).cross(p[2]-p[0]).dot(normals[0]) < 0.
    var indices = [0,1,2] if front else [0,2,1]
    if p[2]!=p[3]: indices.append_array([0,2,3] if front else [0,3,2])
    for i in indices:
        surface.set_normal(normals[i])
        surface.set_uv2(Vector2(slot,0.))
        surface.set_uv(uv[i])
        surface.add_vertex(p[i])

static func at(p: Vector2, h: float) -> Vector3:
    return Vector3(p.x,h,-p.y)

func cafe_edge(p, out, u):
    var drape = .5-.5*cos(TAU*u)
    return [at(p+out*.025,3.94), at(p+out*.54,3.88),
        at(p+out*1.02,3.68), at(p+out*1.24,3.47),
        at(p+out*1.24,3.34-.105*drape)]

func awning(rooms):
    begin()
    var line = rooms.cafe_outline
    var around: float = 0.
    var area: float = 0.
    for i in line.size():
        around += line[i].distance_to(line[i-1])
        area += line[i-1].cross(line[i])
    var wave: float = around / roundf(around/.64)
    var outer = []
    for i in line.size():
        var a: Vector2 = (line[i]-line[i-1]).normalized()
        var b: Vector2 = (line[(i+1)%line.size()]-line[i]).normalized()
        var bisector = (a+b).normalized()
        outer.append(Vector2(bisector.y,-bisector.x)*signf(area)/maxf(.5,bisector.dot(a)))
    var length_so_far = 0.
    for i in line.size():
        var next = (i+1)%line.size()
        var metres = line[i].distance_to(line[next])
        var steps = ceili(metres/(wave*.17))
        var previous = cafe_edge(line[i],outer[i],length_so_far/wave)
        for j in range(1,steps+1):
            var t = float(j)/steps
            var p = line[i].lerp(line[next],t)
            var out = outer[i].lerp(outer[next],t)
            var u1 = (length_so_far+metres*t)/wave
            var u0 = u1-metres/steps/wave
            var current = cafe_edge(p,out,u1)
            for row in 4:
                var slope = [Vector2(.1,.995),Vector2(.38,.925),Vector2(.68,.73),Vector2(1.,0.)][row]
                var n = (at(out.normalized(),0.)*slope.x+Vector3.UP*slope.y).normalized()
                quad([previous[row],current[row],current[row+1],previous[row+1]], [n,n,n,n],
                    u0,u1,[0.,.38,.69,.84][row],[.38,.69,.84,1.][row],CANVAS)
            previous = current
        length_so_far += metres
    finish(rooms.cafe_roof,"Striped terrace awning")

# A rounded projecting lip, with a shadow line between the teal fascia and nickel rail.
func rim(width, depth, radius, z, h):
    var pts = PackedVector3Array()
    for corner in 4:
        var sx = [1.,-1.,-1.,1.][corner]
        var sz = [1.,1.,-1.,-1.][corner]
        for i in 9:
            var angle = (corner+float(i)/8.)*PI*.5
            pts.append(Vector3(sx*(width*.5-radius)+radius*cos(angle),h,
                z+sz*(depth*.5-radius)+radius*sin(angle)))
    return pts

func hood():
    var levels = [[7.1,2.22,.9,4.08,BRASS],[7.26,2.38,.98,4.15,NICKEL],
        [7.30,2.42,1.,4.20,ENAMEL],[7.30,2.42,1.,4.40,NICKEL],
        [7.24,2.36,.97,4.46,BRASS],[7.10,2.22,.90,4.49,SOFFIT]]
    var rows = []
    for row in levels: rows.append(rim(row[0],row[1],row[2],-.48,row[3]))
    for j in levels.size()-1:
        for i in rows[j].size():
            var k = (i+1)%rows[j].size()
            var p = [rows[j][i],rows[j][k],rows[j+1][k],rows[j+1][i]]
            var edge = p[1]-p[0]
            var n = Vector3(edge.z,0.,-edge.x).normalized()
            quad(p,[n,n,n,n],0.,1.,0.,1.,levels[j][4])
    for j in [0,rows.size()-1]:
        var n = Vector3.DOWN if j==0 else Vector3.UP
        var centre = Vector3(0.,levels[j][3],-.48)
        for i in rows[j].size():
            quad([rows[j][i-1],rows[j][i],centre,centre],[n,n,n,n],0.,1.,0.,1.,SOFFIT)

func downlight(centre):
    var profile = [[.18,.028,BRASS],[.19,.0,BRASS],[.145,-.035,OPAL],[.115,-.064,OPAL],[.001,-.073,OPAL]]
    for j in profile.size()-1:
        for i in 12:
            var a = Vector3(cos(TAU*i/12.),0,sin(TAU*i/12.))
            var b = Vector3(cos(TAU*(i+1)/12.),0,sin(TAU*(i+1)/12.))
            var p = centre+Vector3.UP*profile[j][1]
            var q = centre+Vector3.UP*profile[j+1][1]
            var na = (a+Vector3.DOWN).normalized()
            var nb = (b+Vector3.DOWN).normalized()
            quad([p+a*profile[j][0],p+b*profile[j][0],q+b*profile[j+1][0],q+a*profile[j+1][0]],
                [na,nb,nb,na],0.,1.,0.,1.,profile[j][2])

func records(parent):
    begin()
    hood()
    for x in [-2.75,-1.4,0.,1.4,2.75]: downlight(Vector3(x,4.077,.18))
    finish(parent,"Public entrance marquee")
