extends Node

const OFFICE = "res://records/office.tscn"
const FRAME_BUDGET_USEC = 14000
@export var opening_assets: PackedStringArray
var held: Array[Resource] = []

func _ready():
    await get_tree().process_frame
    var deadline := Time.get_ticks_usec() + FRAME_BUDGET_USEC
    for path in opening_assets:
        var asset := ResourceLoader.load(path)
        if not asset:
            failed()
            return
        held.append(asset)
        if Time.get_ticks_usec() >= deadline:
            await get_tree().process_frame
            deadline = Time.get_ticks_usec() + FRAME_BUDGET_USEC
    await get_tree().process_frame
    var mission := load(OFFICE) as PackedScene
    await get_tree().process_frame
    if not mission or get_tree().change_scene_to_packed(mission) != OK:
        failed()

func failed():
    push_error("The Harbour district could not be opened.")
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.dispatchEvent(new Event('harbour-load-failed'))", true)
