extends RefCounted

const L = preload("res://records/office_layout.gd")
const OCCUPANTS = ["0", "1", "2", "3", "councillor"]
const POST_RADIUS_SQUARED = 2.5 * 2.5
const EMPTY = {}

static func sync(g, saved):
    var actors = EMPTY
    var guard = g.location("guard")
    var layers = g.people.layers
    var available = g.fire.alive("guard")
    if not saved.is_empty():
        actors = saved.actors
        if actors.has("guard"): guard = L.point(actors.guard)
        available = saved.get("combat", EMPTY).get("health", EMPTY).get("guard", 1) > 0
        var transit = saved.get("transit")
        layers = transit.get("layers", EMPTY) if transit is Dictionary else EMPTY
    g.mission.post_staffed = available and layers.get("guard", 0) == 0 and guard.distance_squared_to(L.ANCHORS.guard) <= POST_RADIUS_SQUARED
    var councillor = L.point(actors.councillor) if actors.has("councillor") else g.location("councillor")
    g.mission.councillor_at_records = layers.get("councillor", 0) == 0 and (L.VESTIBULE.has_point(councillor) or L.READING_ROOM.has_point(councillor))
    g.nav.open_motor_gate(g.mission.route in ["dispatch", "driver"] and g.mission.leg >= 2)
    g.nav.levels.staff_admitted=g.mission.staff_invitation()
    var admits = g.mission.public_admission()
    if admits != g.nav.reading_admitted:
        g.nav.reading_admitted = admits
        g.world.set_public_admission(admits)
    var navigable = admits
    if not admits and (g.nav.reading_open or not actors.is_empty()):
        for id in OCCUPANTS:
            var at = L.point(actors[id]) if actors.has(id) else g.location(id)
            if layers.get(id,0)>=4 or (layers.get(id,0)==0 and L.past_wicket(at)):
                navigable = true
                break
    g.nav.open_reading_room(navigable)

static func migrate(data):
    var story = data.story
    if story.has("incident_version") or story.phase != "open" or story.route != "" or story.get("front_refused", false):
        return data
    # Earlier shifts sent an otherwise idle Popovic to dispatch at the chime.
    var updated = data.duplicate(true)
    var at = L.ANCHORS.councillor
    updated.actors.councillor = [at.x, at.y]
    updated.aims.erase("councillor")
    updated.story.targets.erase("councillor")
    return updated
