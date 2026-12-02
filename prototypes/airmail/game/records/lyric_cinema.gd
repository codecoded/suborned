extends RefCounted

const FITTINGS=preload("res://records/lyric_marquee.glb")
const METAL=preload("res://records/lyric_marquee.tres")
const PALACE=preload("res://records/lyric_palace.tres")
const PANE=preload("res://records/lyric_glass.tres")
const LEAF=preload("res://records/lyric_foliage.tres")

static func dress(root:Node3D, pieces:Dictionary, distance:float):
    var bounds:AABB=root.get_node(pieces.keys()[0]+"Near").get_aabb()
    for child in root.get_children():
        if child is MeshInstance3D: bounds=bounds.merge(child.get_aabb())
    for piece in pieces:
        for tier in ["Near","Far"]:
            var mesh:MeshInstance3D=root.get_node(piece+tier)
            mesh.material_override=pieces[piece]
            mesh.custom_aabb=bounds
            mesh.visibility_range_end=distance if tier=="Near" else 0.
            mesh.visibility_range_begin=distance if tier=="Far" else 0.
            mesh.visibility_range_begin_margin=0.
            mesh.visibility_range_end_margin=0.
            if pieces[piece]==PANE: mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func install(auditorium:Node3D, studios:Node3D, centre:Vector2):
    var front=FITTINGS.instantiate()
    auditorium.add_child(front)
    front.position=Vector3(centre.x,0.,centre.y)
    var wing=Node3D.new()
    wing.name="Stage fittings"
    studios.add_child(wing)
    wing.position=front.position
    # The rehearsal wing is cut by its own existing occluder. Keep distant wing geometry out of the foyer's LOD bounds.
    for piece in ["Rehearsal","StudioGlass"]:
        for tier in ["Near","Far"]:
            front.get_node(piece+tier).reparent(wing,false)
    dress(front,{"Marquee":METAL,"FoyerGlass":PANE,"CanopyLeaves":LEAF,"Palace":PALACE},54.)
    dress(wing,{"Rehearsal":PALACE,"StudioGlass":PANE},57.)
    var foyer=OmniLight3D.new()
    foyer.name="Foyer ceiling"
    foyer.position=Vector3(-7.80,3.50,-.47)
    foyer.light_color=Color("#ffd297")
    foyer.light_energy=2.10
    foyer.omni_range=8.20
    foyer.light_specular=.46
    foyer.distance_fade_enabled=true
    foyer.distance_fade_begin=31.
    foyer.distance_fade_length=14.
    front.add_child(foyer)
    # One angled pool serves the stage lamps, case and sill. The lantern and remaining sconces use baked light.
    var stage=SpotLight3D.new()
    stage.name="Stage door pool"
    stage.position=Vector3(-5.70,3.83,-27.89)
    stage.basis=Basis.looking_at(Vector3(-.42,-1.,-.42),Vector3.UP)
    stage.light_color=Color("#ffce92")
    stage.light_energy=2.35
    stage.light_specular=.33
    stage.spot_range=6.5
    stage.spot_angle=58.
    stage.distance_fade_enabled=true
    stage.distance_fade_begin=23.
    stage.distance_fade_length=12.
    wing.add_child(stage)
