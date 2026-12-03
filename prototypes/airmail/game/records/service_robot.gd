extends RefCounted

const Mechanism=preload("res://records/service_mechanism.gd")
const Drive=preload("res://records/robot_drive.gd")
const MODELS={
    "Runner":preload("res://records/capsule_service.glb"),
    "Porter":preload("res://records/porter_service.glb"),
    "Clerk":preload("res://records/clerk_service.glb")
}
const RADII={"Runner":.36,"Porter":1.13,"Clerk":.57}
var contacts
var paint=ShaderMaterial.new()
var amber_display

func setup(world):
    contacts=world.streets.machines.contacts
    paint.shader=preload("res://records/service_finish.gdshader")
    paint.set_shader_parameter("service_response",preload("res://records/service_response.png"))
    world.set_floor_light(paint)

func seated(bot,p,people):
    var ground=contacts.ground(p,people.nav.floor_height(p))
    return Vector3(p.x,ground-bot.bottom,p.y)

func dress(bot,role):
    var model=MODELS[role].instantiate()
    bot.body.add_child(model)
    var skeleton=model.get_node("Skeleton3D")
    bot.lods=[skeleton.get_node("StreetDetail"),skeleton.get_node("SquadDetail")]
    for tier in bot.lods:
        for surface in tier.mesh.get_surface_count():
            var original=tier.mesh.surface_get_material(surface)
            if original.resource_name=="HarbourServiceFinish":
                if not paint.get_shader_parameter("paint_sheet"):paint.set_shader_parameter("paint_sheet",original.albedo_texture)
                tier.set_surface_override_material(surface,paint)
            elif role=="Porter":amber_display=original
        tier.position.y=bot.bottom-tier.mesh.get_aabb().position.y
        tier.hide()
    bot.rig=Mechanism.new(skeleton,role,bot.drive.x)
    bot.rig.pose(1.,0.)

func pose(bot,alpha,people,camera):
    var yaw=lerpf(bot.previous_yaw,bot.yaw,alpha)
    var p=bot.previous_axle.lerp(bot.axle,alpha)-Drive.forward(yaw)*bot.drive.x
    var d2=camera.position.distance_squared_to(Vector3(p.x,bot.body.position.y,p.y))
    var near=d2<((24.5 if bot.tier==0 else 22.5)**2)
    var tier=0 if near else (1 if d2<86.*86. else 2)
    if bot.tier!=tier:
        bot.body.visible=tier<2
        if not bot.lods.is_empty():
            bot.lods[0].visible=near
            bot.lods[1].visible=tier==1
        bot.tier=tier
    if tier==2:return
    bot.body.position=seated(bot,p,people)
    bot.body.rotation.y=yaw
    if bot.rig:bot.rig.pose(alpha,lerpf(bot.previous_stroke,bot.stroke,alpha))
