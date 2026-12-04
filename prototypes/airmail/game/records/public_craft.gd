extends RefCounted

const KIT = preload("res://records/public_craft.glb")
const FINISH = preload("res://records/public_craft.tres")

static func install(world):
    var assembly = KIT.instantiate()
    # The carved stones belong to the Records frontage. The planters and signs
    # stay out in the public street when a building hides itself for the squad.
    for piece in assembly.get_children():
        var parent = world.harbour.get_node("records") if piece.name=="ArchiveFriezes" else world.harbour
        piece.material_override = FINISH
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        piece.owner = null
        assembly.remove_child(piece)
        parent.add_child(piece)
    assembly.free()
