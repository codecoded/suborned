extends MeshInstance3D

const SURVEY=preload("res://records/street_pavement.json")
const PRINTS=preload("res://records/street_contact.json")
var cells={}
var faces=[]
var stamps=[]
var batch=ArrayMesh.new()
var poses=PackedVector4Array()
var ink=ShaderMaterial.new()

func _init():
    # Height queries and projected shadows use the same surveyed pavement.
    for row in SURVEY.data.faces:
        var polygon=PackedVector2Array()
        for i in range(1,row.size(),2):polygon.append(Vector2(row[i],row[i+1])*.001)
        faces.append([polygon,row[0]*.001])
    for key in SURVEY.data.cells:
        var coords=key.split_floats(",")
        cells[Vector2i(int(coords[0]),int(coords[1]))]=PackedInt32Array(SURVEY.data.cells[key])
    ink.shader=preload("res://records/street_contact.gdshader")
    ink.set_shader_parameter("contact",preload("res://records/street_contact.png"))
    var shapes=PackedVector4Array()
    shapes.resize(PRINTS.data.size())
    for shape in PRINTS.data.values():
        var r=shape.rect
        shapes[int(shape.tile)]=Vector4(r[0],r[1],1./r[2],1./r[3])
    ink.set_shader_parameter("shapes",shapes)
    poses.resize(32)
    mesh=batch
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func ground(at: Vector2,reference: float) -> float:
    var found=-INF
    for idx in cells.get(Vector2i((at/4.).floor()),[]):
        var face=faces[idx]
        if not Geometry2D.is_point_in_polygon(at,face[0]):continue
        var h:float=face[1]
        if h<=reference+.24 and h>=reference-.34:found=maxf(found,h)
    return reference if found==-INF else found

func track(kind,body,mobile=false):
    assert(stamps.size()<poses.size(),"Increase the shared street contact pose buffer for this roster")
    var shape=PRINTS.data[kind]
    var r=shape.rect
    var rect=Rect2(r[0],r[1],r[2],r[3])
    stamps.append({"body":body,"rect":rect,"tile":int(shape.tile),"mobile":mobile,"active":false,
        "centre":Vector2(INF,INF),"points":PackedVector3Array()})

func survey_patch(stamp,at,yaw):
    var rect:Rect2=stamp.rect
    var centre=Vector2(at.x,at.z)
    var corners=PackedVector2Array()
    if stamp.mobile:
        # The small apron covers a wheel turning or travelling 65 cm before the
        # next survey. Rotation and travel inside it only change a shader uniform.
        var radius=Vector2(maxf(-rect.position.x,rect.end.x),maxf(-rect.position.y,rect.end.y)).length()+.66
        rect=Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2.)
        yaw=0.
    for p in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:
        corners.append(centre+p.rotated(-yaw))
    var bounds=Rect2(corners[0],Vector2.ZERO)
    for p in corners:bounds=bounds.expand(p)
    var lo=Vector2i((bounds.position/4.).floor())
    var hi=Vector2i((bounds.end/4.).floor())
    var selected={}
    var points=PackedVector3Array()
    for x in range(lo.x,hi.x+1):
        for z in range(lo.y,hi.y+1):
            for idx in cells.get(Vector2i(x,z),[]):selected[idx]=true
    for idx in selected:
        var face=faces[idx]
        var height:float=face[1]
        for poly in Geometry2D.intersect_polygons(corners,face[0]):
            for i in range(1,poly.size()-1):
                for p in [poly[0],poly[i],poly[i+1]]:
                    points.append(Vector3(p.x,height+.003,p.y))
    stamp.points=points
    stamp.centre=centre

func draw_near(camera):
    var rebuild=false
    var moved=false
    for i in stamps.size():
        var stamp=stamps[i]
        var body:Node3D=stamp.body
        var at=body.position
        var nearby=body.visible and at.distance_squared_to(camera.position)<38.*38.
        if nearby!=stamp.active:
            rebuild=true
            stamp.active=nearby
        if not nearby:continue
        if stamp.centre.distance_squared_to(Vector2(at.x,at.z))>.65*.65:
            survey_patch(stamp,at,body.rotation.y)
            rebuild=true
        var pose=Vector4(at.x,at.y,at.z,body.rotation.y)
        if not poses[i].is_equal_approx(pose):
            poses[i]=pose
            moved=true
    if moved:ink.set_shader_parameter("poses",poses)
    if not rebuild:return
    var points=PackedVector3Array()
    var ids=PackedVector2Array()
    for i in stamps.size():
        var stamp=stamps[i]
        if not stamp.active:continue
        points.append_array(stamp.points)
        var tags=PackedVector2Array()
        tags.resize(stamp.points.size())
        tags.fill(Vector2(i,stamp.tile))
        ids.append_array(tags)
    batch.clear_surfaces()
    if points.is_empty():return
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=points
    arrays[Mesh.ARRAY_TEX_UV]=ids
    batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    batch.surface_set_material(0,ink)
