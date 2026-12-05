extends RefCounted

const KIT=preload("res://records/records_control.glb")
const FINISH=preload("res://records/records_control.tres")
var finish: ShaderMaterial
var receivers: Array[ShaderMaterial]=[]
var bounds: AABB
var lamp_state
var camera_state

func install(world, nav):
    var site=nav.HARBOUR.data.controlCabinet
    var r=nav.rect(site.rect)
    var body=KIT.instantiate()
    body.name="Records control cabinet"
    world.harbour.add_child(body)
    body.rotation.y=-PI*.5
    var base=nav.floor_height(r.get_center())
    body.position=Vector3(r.position.x+site.headInset,base,r.get_center().y)
    finish=FINISH.duplicate()
    var close=body.get_node("ControlNear") as MeshInstance3D
    var play=body.get_node("ControlPlay") as MeshInstance3D
    var local_bounds=close.get_aabb().merge(play.get_aabb())
    for tier in [close,play]:
        tier.material_override=finish
        tier.custom_aabb=local_bounds
    close.visibility_range_end=20.
    play.visibility_range_begin=close.visibility_range_end
    bounds=body.transform*local_bounds
    world.occluders.append([body,[bounds]])

func distance_to_hit(origin: Vector3, ray: Vector3, occluders: Array) -> float:
    var hit=bounds.intersects_ray(origin,ray)
    if hit==null: return INF
    var before=hit-ray*.025
    for item in occluders:
        if not item[0].is_visible_in_tree(): continue
        for box in item[1]:
            if box!=bounds and box.intersects_segment(origin,before)!=null: return INF
    return origin.distance_to(hit)

func sync(story):
    var live=not story.held.get("cabinet",false)
    if camera_state!=live:
        finish.set_shader_parameter("camera_live",live)
        camera_state=live
    if lamp_state!=story.entrance_lamps_on:
        lamp_state=story.entrance_lamps_on
        finish.set_shader_parameter("lamps_on",lamp_state)
        for surface in receivers:
            surface.set_shader_parameter("lamp_power",1. if lamp_state else 0.)
