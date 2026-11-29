@tool
extends Node3D

const FINISHES = preload("res://roadkit/finishes.gd")
const PIECES = {
    "straight_12":preload("res://roadkit/modules/straight_12.glb"),
    "straight_13":preload("res://roadkit/modules/straight_13.glb"),
    "junction_t":preload("res://roadkit/modules/junction_t.glb"),
    "junction_four":preload("res://roadkit/modules/junction_four.glb"),
    "corner_return":preload("res://roadkit/modules/corner_return.glb"),
    "stud_crossing":preload("res://roadkit/modules/stud_crossing.glb"),
    "tram_stop":preload("res://roadkit/modules/tram_stop.glb"),
    "tram_track":preload("res://roadkit/modules/tram_track.glb"),
    "tram_junction":preload("res://roadkit/modules/tram_junction.glb"),
    "boarding_bay":preload("res://roadkit/modules/boarding_bay.glb")}
@export_enum("straight_12","straight_13","junction_t","junction_four","corner_return","stud_crossing","tram_stop","tram_track","tram_junction","boarding_bay") var piece: String="straight_12":
    set(value):
        piece=value
        if is_node_ready(): rebuild()
static var finishes
var installed

func _ready(): rebuild()

func rebuild():
    if installed:
        remove_child(installed)
        installed.queue_free()
    if finishes==null:
        finishes=FINISHES.new()
        finishes.asphalt.set_shader_parameter("local_wear",false)
    installed=PIECES[piece].instantiate()
    add_child(installed)
    finishes.apply(installed)
