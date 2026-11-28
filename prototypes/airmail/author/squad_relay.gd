extends SceneTree

# Exercise the same controls used to follow the delivery in the player.
var city
var faults = []
var holders = {}


func _initialize():
    call_deferred("run")


func check(ok, message):
    if not ok and message not in faults:
        faults.append(message)


func key(code):
    var event = InputEventKey.new()
    event.keycode = code
    event.pressed = true
    root.push_input(event, true)


func run():
    if not "memory=1" in OS.get_cmdline_user_args():
        push_error("Use memory=1 to isolate the save.")
        quit(1)
        return
    city = load("res://street.tscn").instantiate()
    root.add_child(city)
    await process_frame
    city.set_process(false)
    var start = city.guide.position
    key(KEY_TAB)
    key(KEY_F)
    check(not city.plan_marks.following, "Follow started without an order.")
    key(KEY_E)
    key(KEY_1)
    key(KEY_F)
    for i in 1200:
        city._process(1. / 30.)
        if not city.orders.pending.is_empty():
            var actor = city.orders.chain[city.orders.heard]
            holders[actor] = true
            check(city.plan_marks.focus == actor, "Lost the active messenger.")
        if city.orders.done[0] and city.court.gate_lift > .99:
            break
    check(holders.size() == 3 and city.orders.done[0], "Could not follow the whole relay.")
    check(city.plan_marks.following and city.plan_marks.focus == 2, "Lost Gustav as the shutter opened.")
    check(city.guide.position.is_equal_approx(start), "Watching someone moved the Fixer.")
    var offset = city.orders.person(2).position - start
    check(city.plan_marks.pan.distance_to(offset) < 1., "Gustav left the centre of the view.")
    key(KEY_F)
    for i in 75:
        city._process(1. / 30.)
    check(
        not city.plan_marks.following and city.plan_marks.pan.length() < .02,
        "F failed to return to the Fixer."
    )
    key(KEY_H)
    city.update_camera()
    check(not city.plan_marks.visible, "H left the tactical marks on screen.")
    key(KEY_H)
    key(KEY_TAB)
    check(not city.iso and not city.plan_marks.visible, "Tactical marks appeared in street view.")
    if city.court_audio:
        city.court_audio.silence()
    for issue in faults:
        push_error(issue)
    print("Squad relay: ", holders.size(), " messengers, ", faults.size(), " failures.")
    quit(0 if faults.is_empty() else 1)
