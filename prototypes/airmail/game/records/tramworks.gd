extends RefCounted

const LAYOUT=preload("res://records/tramworks_lane.json")
const STOCK=preload("res://records/tramworks.tres")
const KIT=preload("res://records/tramworks_receiving.glb")

static func install(world):
    var front=LAYOUT.data.front
    var yard=KIT.instantiate()
    yard.name="Tramworks receiving"
    yard.position=Vector3(front[0],0.,front[1])
    yard.rotation.y=PI
    world.set_floor_light(STOCK)
    for panel:MeshInstance3D in yard.find_children("*","MeshInstance3D",true,false):
        panel.material_override=STOCK
    world.harbour.add_child(yard)
