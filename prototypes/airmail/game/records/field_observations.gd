extends RefCounted

# Orders belong to the operative in the street. Selection only chooses which
# conversation the player hears. Completed observations belong to the cell.
# The baked glance looks across the operative's shoulder at about minus 38 degrees of yaw.
const WATCH_STANCE_ANGLE = deg_to_rad(36.)
var game
var jobs = {}
var check_in = 0.

func can_observe(agent, role, verb):
    if not game.mission.can_read_lead(role, verb, agent): return false
    return in_reach(agent, role, verb)

func in_reach(agent, role, verb):
    var actor = str(agent)
    if not game.fire.alive(actor) or not game.fire.alive(role): return false
    if game.people.trips.has(actor) or game.world.rail.tickets.has(actor): return false
    if not game.people.nodes[role].visible or game.fire.fighters[actor].order != "": return false
    var origin = game.people.nodes[actor].global_position + Vector3.UP * 1.6
    var person = game.people.nodes[role].global_position
    var head = person + Vector3.UP * 1.6
    var reach = game.mission.lead_range(verb, agent)
    if origin.distance_squared_to(head) > reach * reach: return false
    var sight = game.fire.targets
    if verb == "watch": return sight.sees_person(origin, person)
    var partner = game.people.listening_partner(role)
    if partner == null: return false
    var other_voice = partner + Vector3.UP * 1.6
    return origin.distance_squared_to(other_voice) <= reach * reach and sight.clear_line(origin, head) and sight.clear_line(origin, other_voice)

func begin(agent, role, verb):
    if not can_observe(agent, role, verb): return false
    var current = jobs.get(agent, {})
    if current.get("role") == role and current.get("verb") == verb: return true
    var lines = game.mission.lead_lines(role) if verb == "listen" else []
    if verb == "listen" and lines.is_empty(): return false
    var actor = str(agent)
    game.cancel_talk()
    game.people.paths[actor] = PackedVector2Array()
    game.people.aims.erase(actor)
    game.people.formation.erase(actor)
    start_pose(actor, verb)
    if verb == "listen":
        var direction = game.people.point(game.people.nodes[role]) - game.people.point(game.people.nodes[actor])
        if direction.length_squared() > .01: game.people.nodes[actor].rotation.y = atan2(direction.x,direction.y)
    jobs[agent] = {"role": role, "verb": verb, "lines": lines, "index": 0,
        "left": line_seconds(lines[0]) if verb == "listen" else float(game.mission.DATA.data.watch_seconds)}
    if jobs.size() == 1: check_in = 0.
    game.ui.redraw()
    game.save_game()
    return true

func start_pose(actor, verb, elapsed = 0.):
    game.people.motion.activity(game.people, actor, verb)
    if verb == "watch":
        var player = game.people.animations[actor]
        if player.current_animation == game.people.clips[actor].watch:
            player.seek(elapsed, true)

func line_seconds(words):
    return clampf(1.5 + words.length() * .044, 2.7, 7.)

func cancel(agent):
    if jobs.erase(agent):
        var id=str(agent)
        game.people.motion.resting.erase(id)
        if game.people.paths[id].is_empty(): game.people.motion.still(game.people,id,game)

func advance(dt):
    if jobs.is_empty(): return
    for agent in jobs:
        var job = jobs[agent]
        if job.verb != "watch": continue
        var fighter = game.fire.fighters[str(agent)]
        if fighter.order != "": continue
        var actor = game.people.nodes[str(agent)]
        var direction = game.people.point(game.people.nodes[job.role]) - game.people.point(actor)
        if direction.length_squared() > .01:
            var stance = 0. if fighter.armed else WATCH_STANCE_ANGLE
            actor.rotation.y = lerp_angle(actor.rotation.y, atan2(direction.x, direction.y) + stance, 1. - exp(-5. * dt))
    check_in += dt
    if check_in < .12: return
    var elapsed = check_in
    check_in = 0.
    for agent in jobs.keys():
        var job = jobs[agent]
        if not still_valid(agent, job): continue
        job.left -= elapsed
        while job.left <= 0. and jobs.has(agent):
            advance_line(agent, job)

func still_valid(agent, job):
    if not game.mission.can_read_lead(job.role, job.verb, agent):
        cancel(agent)
        return false
    if in_reach(agent, job.role, job.verb): return true
    cancel(agent)
    var why = "lost earshot." if job.verb == "listen" else "lost sight."
    game.feedback("%s %s" % [game.L.CREW[agent], why])
    return false

func next_line(agent):
    var job = jobs.get(agent, {})
    if job.get("verb") != "listen" or not still_valid(agent, job): return
    job.left = 0.
    advance_line(agent, job)

func advance_line(agent, job):
    if job.verb == "listen" and job.index + 1 < job.lines.size():
        job.index += 1
        job.left += line_seconds(job.lines[job.index])
        return
    cancel(agent)
    var at = game.people.nodes[job.role].global_position
    game.mission.record_sighting(job.role, at)
    if game.mission.read_lead(job.role, job.verb, agent):
        game.ui.redraw()
        game.save_game()

func state():
    var saved = {}
    for agent in jobs:
        var job = jobs[agent]
        var entry = {"role":job.role, "verb":job.verb, "index":job.index, "left":job.left}
        if job.verb == "listen": entry["partner"] = game.people.speakers.listening_state(game.people,job.role)
        saved[str(agent)] = entry
    return saved

func restore(saved):
    jobs.clear()
    check_in = 0.
    if saved is not Dictionary or saved.is_empty(): return
    game.people.update_cast_feet()
    for agent in game.L.CREW.size():
        var value = saved.get(str(agent))
        if value is not Dictionary: continue
        var role = value.get("role", "")
        var verb = value.get("verb", "")
        if not game.mission.can_read_lead(role, verb, agent): continue
        var lines = game.mission.lead_lines(role) if verb == "listen" else []
        var index = int(value.get("index", 0))
        if index < 0 or (verb == "listen" and index >= lines.size()): continue
        if verb == "listen": game.people.speakers.restore_listener_partner(game.people,role,value.get("partner"))
        if not in_reach(agent, role, verb): continue
        var duration = line_seconds(lines[index]) if verb == "listen" else float(game.mission.DATA.data.watch_seconds)
        var left = clampf(float(value.get("left", duration)), 0., duration)
        start_pose(str(agent), verb, duration - left)
        jobs[agent] = {"role":role, "verb":verb, "lines":lines, "index":index, "left":left}
