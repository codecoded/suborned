extends RefCounted


static func handle(city, event):
    if city.timings:
        return
    if city.iso and city.plan_marks:
        if event is InputEventPanGesture:
            city.plan_marks.drag_map(event.position, -event.delta * 24.)
            return
        if event is InputEventMagnifyGesture and event.factor > 0:
            city.zoom = clampf(city.zoom / event.factor, 10., 34.)
            city.update_camera()
            return
        if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
            city.plan_marks.drag_map(event.position, event.relative)
            return
        if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
            var direction = Vector2(float(event.keycode == KEY_LEFT) - float(event.keycode == KEY_RIGHT),
                float(event.keycode == KEY_UP) - float(event.keycode == KEY_DOWN))
            city.plan_marks.drag_map(city.get_viewport().get_visible_rect().get_center(), direction * 36.)
            return
    if event is InputEventKey and event.pressed and not event.echo:
        var key = event.keycode
        var dialogue = city.dialogue
        if dialogue and key == KEY_E:
            if dialogue.speaker >= 0:
                dialogue.close()
            elif city.cell.has_member(city.cell.FIXER) and dialogue.nearest() >= 0:
                dialogue.open(dialogue.nearest())
            return
        if dialogue and dialogue.speaker >= 0:
            if key == KEY_ESCAPE:
                dialogue.close()
                return
            if key in [KEY_1, KEY_2, KEY_3]:
                dialogue.choose(key - KEY_1)
                return
        if city.iso and city.cell and (not dialogue or dialogue.speaker < 0):
            if key == KEY_C:
                city.plan_marks.cycle_subject()
                return
            if key == KEY_F:
                city.plan_marks.toggle_follow()
                return
            if key >= KEY_0 and key <= KEY_4:
                city.cell.select_member(key - KEY_1, event.shift_pressed)
                return
        match key:
            KEY_TAB:
                if city.court:
                    if city.iso:
                        city.court_heading = city.yaw
                        city.yaw = city.street_heading
                        if city.cell.solo() < 0:
                            city.cell.select_member(city.cell.FIXER)
                    else:
                        city.street_heading = city.yaw
                        city.yaw = city.court_heading
                city.iso = not city.iso
                city.update_hint()
                city.update_camera()
            KEY_H:
                city.hud.visible = not city.hud.visible
            KEY_L:
                var looks = city.arcade_light.LOOKS
                city.arcade_light.set_look(looks[(looks.find(city.arcade_light.look) + 1) % looks.size()])
                city.update_hint()
            KEY_ESCAPE:
                city.leave_block()
    if event is InputEventMouseMotion:
        if event.button_mask & MOUSE_BUTTON_MASK_RIGHT or (event.alt_pressed and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
            city.yaw -= event.relative.x * .007
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            city.zoom = clampf(city.zoom - 2, 10 if city.court else 14, 34)
        if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            city.zoom = clampf(city.zoom + 2, 10 if city.court else 14, 34)
        if event.button_index == MOUSE_BUTTON_LEFT and not event.alt_pressed:
            click(city, event)


static func click(city, event):
    if city.cell and city.iso:
        var operative = city.cell.pick(event.position)
        if operative >= 0:
            city.cell.select_member(operative, event.shift_pressed)
            return
    if city.dialogue:
        var contact = city.dialogue.pick(event.position)
        if contact >= 0:
            if not city.cell.has_member(city.cell.FIXER):
                city.cell.select_member(city.cell.FIXER)
            city.dialogue.visit(contact)
            return
        city.dialogue.close()
    var ground = Plane(Vector3.UP, .16)
    var point = ground.intersects_ray(city.camera.project_ray_origin(event.position), city.camera.project_ray_normal(event.position))
    if point != null:
        var target = Vector2(point.x, point.z)
        if city.cell:
            city.cell.issue(target)
        else:
            city.walk_to(target)
