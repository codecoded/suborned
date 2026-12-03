extends RefCounted

const MODELS={
    "Runner":[preload("res://records/capsule_1.glb"),preload("res://records/capsule_2.glb")],
    "Porter":[preload("res://records/porter_1.glb"),preload("res://records/porter_2.glb")],
    "Clerk":[preload("res://records/clerk_1.glb"),preload("res://records/clerk_2.glb")]
}
const RADII={"Runner":.36,"Porter":1.13,"Clerk":.57}
var far_meshes={}
var contacts
var paint=ShaderMaterial.new()

func setup(world):
    contacts=world.streets.machines.contacts
    paint.shader=preload("res://records/service_finish.gdshader")
    paint.set_shader_parameter("service_response",preload("res://records/service_response.png"))
    world.set_floor_light(paint)

func finish(source):
    if source.resource_name!="HarbourServiceFinish":return source
    if not paint.get_shader_parameter("paint_sheet"):paint.set_shader_parameter("paint_sheet",source.albedo_texture)
    return paint

func seated(bot,p,people):
    var ground=contacts.ground(p,people.nav.floor_height(p))
    return Vector3(p.x,ground-bot.bottom,p.y)

func far_mesh(role):
    if far_meshes.has(role): return far_meshes[role]
    var model=MODELS[role][1].instantiate()
    var groups={}
    for part in model.find_children("*","MeshInstance3D",true,false):
        var at=part.transform
        var parent=part.get_parent()
        while parent!=model:
            at=parent.transform*at
            parent=parent.get_parent()
        for surface in part.mesh.get_surface_count():
            var material=finish(part.mesh.surface_get_material(surface))
            if not groups.has(material):
                var tool=SurfaceTool.new()
                tool.begin(Mesh.PRIMITIVE_TRIANGLES)
                tool.set_material(material)
                groups[material]=tool
            groups[material].append_from(part.mesh,surface,at)
    var mesh=ArrayMesh.new()
    for tool in groups.values(): tool.commit(mesh)
    model.free()
    far_meshes[role]=mesh
    return mesh

func dress(bot,role):
    var detail=MODELS[role][0].instantiate()
    bot.body.add_child(detail)
    for part in detail.find_children("*","MeshInstance3D",true,false):
        for surface in part.mesh.get_surface_count():
            var original=part.mesh.surface_get_material(surface)
            if original.resource_name=="HarbourServiceFinish":
                part.set_surface_override_material(surface,finish(original))
    var silhouette=MeshInstance3D.new()
    silhouette.mesh=far_mesh(role)
    silhouette.position.y=bot.bottom-silhouette.mesh.get_aabb().position.y
    bot.body.add_child(silhouette)
    bot.lods=[detail,silhouette]
    detail.hide()
    for part in detail.find_children("*","Node3D",true,false):
        if "Wheel" in String(part.name): bot.wheels.append(part)
        if String(part.name).ends_with("_Head"): bot.head=part
    bot.flag=detail.find_child("Runner_Flag",true,false)
    bot.radius=RADII[role]

func pose(bot,alpha,dt,people,camera):
    var p=bot.prev.lerp(bot.at,alpha)
    var d2=camera.position.distance_squared_to(Vector3(p.x,bot.body.position.y,p.y))
    var near=d2<((24.5 if bot.tier==0 else 22.5)**2)
    var tier=0 if near else (1 if d2<86.*86. else 2)
    if bot.tier!=tier:
        bot.body.visible=tier<2
        if not bot.lods.is_empty():
            bot.lods[0].visible=near
            bot.lods[1].visible=tier==1
        bot.tier=tier
    if tier==2: return
    bot.body.position=seated(bot,p,people)
    bot.body.rotation.y=lerp_angle(bot.body.rotation.y,bot.yaw,1.-exp(-dt*8.))
    if near and not bot.lods.is_empty():
        for wheel in bot.wheels: wheel.rotation.x=lerpf(bot.last_spin,bot.spin,alpha)
        if bot.flag:bot.flag.rotation.x=lerp_angle(bot.flag.rotation.x,-.92 if bot.wait>.3 else 0.,1.-exp(-dt*7.))
        if bot.head:bot.head.rotation.y=lerp_angle(bot.head.rotation.y,.35*sin(bot.wait*2.) if bot.wait>0. else 0.,1.-exp(-dt*6.))
