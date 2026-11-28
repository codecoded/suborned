extends SceneTree

var city
var failures = []


func _initialize():
    call_deferred("run")


func check(ok, detail):
    if not ok and detail not in failures:
        failures.append(detail)


func input(event):
    root.push_input(event, true)


func key(code, shift = false):
    var event = InputEventKey.new()
    event.keycode = code
    event.shift_pressed = shift
    event.pressed = true
    input(event)


func click(world: Vector3, shift = false):
    var event = InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = true
    event.shift_pressed = shift
    event.position = city.camera.unproject_position(world)
    input(event)


func step(frames):
    for frame in frames:
        city._process(1. / 30.)


func run():
    if "memory=1" not in OS.get_cmdline_user_args():
        push_error("Pass -- memory=1 to keep the player's deliveries separate.")
        quit(1)
        return
    root.size = Vector2i(1280, 720)
    city = load("res://street.tscn").instantiate()
    root.add_child(city)
    await process_frame
    city.set_process(false)
    var cell = city.cell
    var starts = []
    for actor in cell.members:
        starts.append(actor.position)
        check(city.block.clear_at(city.orders.point(actor), .30), "A member started inside scenery.")
        for clip in ["idle", "walk"]:
            check(city.animation(actor, clip) != null, "Missing agent animation.")
        city.animation(actor, "idle")
    key(KEY_TAB)
    key(KEY_1)
    check(cell.solo() == 0, "1 did not select the Scout.")
    click(Vector3(-5, .16, -13))
    step(180)
    check(city.orders.point(cell.members[0]).distance_to(Vector2(-5, -13)) < .15, "The Scout missed the pavement click.")
    for i in [1, 2, 3]:
        check(cell.members[i].position.is_equal_approx(starts[i]), "Moving one member moved another.")
    key(KEY_TAB)
    check(not city.iso and cell.street_member() == cell.members[0], "Street camera lost the selected Scout.")
    key(KEY_TAB)
    key(KEY_3, true)
    check(cell.selection == 5, "Shift-select lost the Scout or Tech.")
    key(KEY_0)
    check(cell.selection == cell.ALL, "0 failed to select the cell.")
    var goal = Vector2(-3, -15)
    click(Vector3(goal.x, .16, goal.y))
    for i in 4:
        check(cell.goal_for(i) != null, "A member missed a group order.")
    for frame in 220:
        step(1)
        for actor in cell.members:
            check(city.block.clear_at(city.orders.point(actor)), "A member walked through scenery.")
    for i in 4:
        check(cell.goal_for(i) == null and city.orders.point(cell.members[i]).distance_to(goal) < 3.4,
            "A member failed to reach the group destination.")
        for j in i:
            check(cell.members[i].position.distance_to(cell.members[j].position) > .89, "Members stacked at the destination.")
    click(cell.members[2].position + Vector3.UP * .9)
    check(cell.solo() == 2, "Clicking Tech in the street failed to select him.")
    key(KEY_H)
    check(not cell.strip.is_visible_in_tree(), "Hidden interface left the portrait rail on screen.")
    key(KEY_H)
    key(KEY_TAB)
    check(not cell.strip.is_visible_in_tree(), "Portrait rail leaked into street view.")
    if city.court_audio:
        city.court_audio.silence()
    for message in failures:
        push_error(message)
    print("Cell controls: ", cell.members.size(), " operatives, ", failures.size(), " failures.")
    quit(0 if failures.is_empty() else 1)
