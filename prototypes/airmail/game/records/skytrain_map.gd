extends ColorRect

const PRINT = preload("res://records/meridian_rail_map.png")

func setup(ui):
    ui.root.add_child(self)
    hide()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    color=Color("#19171bee")
    mouse_filter=Control.MOUSE_FILTER_STOP
    var content=VBoxContainer.new()
    add_child(content)
    content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    content.offset_left=16
    content.offset_right=-16
    content.offset_top=10
    content.offset_bottom=-14
    var close=ui.action(content,"Back to street",hide)
    close.size_flags_horizontal=Control.SIZE_SHRINK_END
    var paper=TextureRect.new()
    paper.texture=PRINT
    paper.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    paper.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    paper.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    paper.size_flags_vertical=Control.SIZE_EXPAND_FILL
    paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
    content.add_child(paper)

# The print is mounted on the face towards Fountain Court. Only its visible side reads.
func hits_case(game, origin: Vector3, ray: Vector3) -> bool:
    if ray.z<=.015:
        return false
    var hall=game.L.HARBOUR.data.ticketHall
    var centre=game.L.rect(hall.rect).get_center()
    var mount=hall.courtMap
    var target=Vector3(centre.x+mount[0],mount[1],centre.y+mount[2]-.055)
    var distance=(target.z-origin.z)/ray.z
    if distance<=0. or distance>40.:
        return false
    var hit=origin+ray*distance
    if absf(hit.x-target.x)>mount[3]*.5 or absf(hit.y-target.y)>mount[4]*.5:
        return false
    for entry in game.world.occluders:
        if entry[0].is_visible_in_tree():
            for box in entry[1]:
                if box.intersects_segment(origin,hit-ray*.04)!=null:
                    return false
    return true
