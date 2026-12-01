extends RefCounted
# All plantings share the original opaque, textured, LOD-equipped terrace asset.
# The boxes are fixed to the Lido's plan and follow the same origin as its walks.
static func place(world):
    var garden=world.layout.HARBOUR.data.lidoGarden
    var anchor=Vector3(garden.origin[0],0.,garden.origin[1])
    var plants=[]
    for x in garden.gallery:
        for i in 5:
            var basis=Basis(Vector3.UP,i*2.4+x).scaled_local(Vector3(1.05,1.23+.15*(i%2),1.1))
            plants.append(Transform3D(basis,anchor+Vector3(x+(i-2)*.83,10.14,-20.58)))
    for bed in garden.cascade:
        for i in 7:
            var t=i/6.
            var basis=Basis(Vector3.UP,2.4*i).scaled_local(Vector3(1.32,1.05+.24*sin(i),1.17))
            plants.append(Transform3D(basis,anchor+Vector3(bed[0]+(t-.5)*(bed[1]-.45),10.08,-16.48)))
            if i%2==1:
                var trailing=Basis(Vector3.RIGHT,1.76).scaled_local(Vector3(.88,1.4,1.02))
                plants.append(Transform3D(trailing,anchor+Vector3(bed[0]+(t-.5)*bed[1],9.60,-16.04)))
    for bed in garden.court:
        for i in 8:
            var a=i*TAU/7.
            var radius=0. if i==7 else bed[2]*.58
            var at=anchor+Vector3(bed[0]+cos(a)*radius,.71,bed[1]+sin(a)*radius)
            var basis=Basis(Vector3.UP,a+.41).scaled_local(Vector3(1.2,1.42 if i==7 else .99,1.16))
            plants.append(Transform3D(basis,at))
    world.heritage.instances(world.harbour.get_node("Sunset_Lido"),"TerracePlanting",plants,false)

# Routes are local to the two fenced pool outlines. The CPU uploads this once.
# Swimming and turning run in the shared opaque material, outside the street bake.
static func bathers(world):
    var base=preload("res://records/lido_bathers.glb").instantiate()
    var mesh=base.find_children("*","MeshInstance3D",true,false)[0].mesh
    var finish=ShaderMaterial.new()
    finish.shader=preload("res://records/lido_bather.gdshader")
    var origin=world.layout.HARBOUR.data.lidoGarden.origin
    var lanes=[[
        Vector4(-10.,-4.2,.16,.79),Vector4(-5.4,-4.7,-.27,.78),Vector4(-.8,-2.6,.34,.67),
        Vector4(-8.1,.2,-.19,.73),Vector4(-3.8,2.5,.45,.79),Vector4(.8,.4,-.22,.63)],
        [Vector4(5.3,14.9,.17,.36),Vector4(8.7,14.,-.25,.42),Vector4(9.0,17.,.32,.43)]]
    for basin in lanes.size():
        var water=world.FLOOR_LIGHT.data.waterBasins[basin+1]
        var group=MultiMesh.new()
        group.transform_format=MultiMesh.TRANSFORM_3D
        group.use_custom_data=true
        group.mesh=mesh
        group.instance_count=lanes[basin].size()
        var lo=Vector3(water.area[0],water.height-.32,water.area[1])
        var hi=Vector3(water.area[2],water.height+.52,water.area[3])
        group.custom_aabb=AABB(lo,hi-lo)
        for i in group.instance_count:
            var lane:Vector4=lanes[basin][i]
            group.set_instance_transform(i,Transform3D(Basis(Vector3.UP,lane.z), Vector3(origin[0]+lane.x,water.height,origin[1]+lane.y)))
            group.set_instance_custom_data(i,Color(fposmod(.17+i*.381+basin*.47,1.),fposmod(.23+i*.379,1.),fposmod(.28+i*.417,1.),lane.w))
        var node=MultiMeshInstance3D.new()
        node.name=water.name+" swimmers"
        node.multimesh=group
        node.material_override=finish
        node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.visibility_range_end=80.
        world.add_child(node)
    base.free()
