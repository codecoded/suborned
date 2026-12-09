extends Node3D

const BANK = preload("res://records/harbour_sounds.json")
const STOCK = preload("res://records/audio/stock.gd").CLIPS
const Traffic = preload("res://records/audio/traffic_audio.gd")
const MIX = "Harbour mix"
var city
var listener = AudioListener3D.new()
var traffic = Traffic.new()
var crowd_step_at = 0.
var pools = [[], []]
var buses = {}
var bus_trim = -3. if OS.has_feature("web") else 0.
var last = {}
var counts = {} # Populated only by the offline scene test.
var time = 0.
var muted = false
var street
var room
var patrol
var interior_mix = 0.
var dialogue_mix = 0.
var speaking = false
var walker = ""
var last_position = Vector3.ZERO
var walk_distance = 0.
var foot = 0
var room_id = ""
var riding_lift = false

func setup(game):
    city = game
    for id in STOCK: STOCK[id].loop = BANK.data.cues[id].loop
    add_child(listener)
    listener.make_current()
    if not OS.has_feature("web") and AudioServer.get_bus_index(MIX) < 0:
        var master = add_bus(MIX)
        # Unity's listener compressor. Web sample buses go directly to Master
        # and get the same headroom on each group.
        var compressor = AudioEffectCompressor.new()
        compressor.threshold = -6.
        compressor.ratio = 4.
        compressor.attack_us = 5000.
        compressor.release_ms = 100.
        AudioServer.add_bus_effect(master, compressor)
        AudioServer.set_bus_volume_db(master, -3.)
    for group in BANK.data.buses:
        if group == "master": continue
        var bus_name = "Harbour " + str(group)
        var index = AudioServer.get_bus_index(bus_name)
        if index < 0: index = add_bus(bus_name)
        if not OS.has_feature("web"): AudioServer.set_bus_send(index, MIX)
        buses[group] = index
        AudioServer.set_bus_volume_db(index, BANK.data.buses[group].db + bus_trim)
    for type in 2:
        for i in (12 if type else 4):
            var player = make_voice(type != 0)
            pools[type].append({"player":player, "id":"", "start":-1.})
    street = loop_voice("street_bed_even")
    room = loop_voice("room_tone")
    patrol = loop_voice("patrol_loop")
    traffic.setup(self)
    reset_observation()

func add_bus(bus_name):
    AudioServer.add_bus()
    var index = AudioServer.bus_count - 1
    AudioServer.set_bus_name(index, bus_name)
    return index

func make_voice(spatial):
    var player = AudioStreamPlayer3D.new() if spatial else AudioStreamPlayer.new()
    add_child(player)
    return player

func configure(player, id):
    var row = BANK.data.cues[id]
    player.stream = STOCK[id]
    player.bus = AudioServer.get_bus_name(buses[row.mix_group])
    if player is AudioStreamPlayer3D:
        var space = BANK.data.spatial[row.spatial]
        player.unit_size = space.minDistanceM
        player.max_distance = space.maxDistanceM
        player.panning_strength = space.blend
        player.max_db = 0.

func loop_voice(id):
    var spatial = BANK.data.spatial[BANK.data.cues[id].spatial].blend > 0
    var player = make_voice(spatial)
    configure(player, id)
    player.volume_db = -80.
    return player

func level(player, gain, offset = 0.):
    if gain < .001 or muted:
        if player.playing: player.stop()
        return
    player.volume_db = linear_to_db(gain)
    if not player.playing and not city.running_test: player.play(offset)

func cue(id, at = Vector3.ZERO, gain = 1.):
    if not city or muted: return
    var row = BANK.data.cues[id]
    if time - last.get(id, -10000.) < row.cooldown_s: return
    last[id] = time
    if city.running_test:
        counts[id] = counts.get(id, 0) + 1
        return
    var spatial = BANK.data.spatial[row.spatial].blend > 0
    var pool = pools[int(spatial)]
    var free = null
    var own = []
    var oldest = pool[0]
    for slot in pool:
        if slot.player.playing:
            if slot.id == id: own.append(slot)
        elif free == null: free = slot
        if slot.start < oldest.start: oldest = slot
    var chosen = free if free != null else oldest
    if own.size() >= row.voices_max:
        chosen = own[0]
        for slot in own:
            if slot.start < chosen.start: chosen = slot
    var player = chosen.player
    player.stop()
    configure(player, id)
    chosen.id = id
    chosen.start = time
    if spatial: player.global_position = at
    player.volume_db = linear_to_db(gain)
    player.play()

func dialogue(on):
    if not city or speaking == on: return
    speaking = on
    cue("cut_in" if on else "cut_out")

func reset_observation():
    walker = ""
    walk_distance = 0.
    last.clear()

func update_walker():
    var id = str(city.active)
    var at = city.people.nodes[id].position
    var flat = Vector2(at.x, at.z)
    var current = city.nav.rooms.at_room(flat) if city.people.on_ground(id) else ""
    var trip=city.people.trips.get(id,{})
    var lift=trip.get("stage")=="riding" and trip.lift<city.nav.levels.lifts.size()
    if walker == id:
        var distance = flat.distance_to(Vector2(last_position.x, last_position.z))
        if distance < 2. and current != room_id:
            if current == "cafe_door": cue("cafe_bell")
            elif room_id == "cafe_door": cue("cafe_door")
        # The cabinet relay also makes a quiet landing contact when the lift stops.
        if riding_lift and not lift and distance < 2.: cue("camera_click", at, .38)
        var on_train = city.world.rail.tickets.get(id, {}).get("on", -1) >= 0
        if not lift and not on_train and distance > .001 and distance < 2. and city.fire.alive(id):
            walk_distance += distance
            var player=city.people.animations[id]
            var verb=String(player.current_animation).get_file().trim_suffix("_armed")
            var kind="walk" if verb=="stride_walk" else verb
            var interval=player.current_animation_length*city.people.motion.reference_speed(id,kind)*.5
            if interval>.10 and walk_distance >= interval:
                walk_distance = fmod(walk_distance, interval)
                foot = 1 - foot
                cue("foot_concrete_" + str(foot + 1), at, .78)
        elif distance >= 2. or lift or on_train: walk_distance = 0.
    else:
        walk_distance = 0.
    walker = id
    last_position = at
    riding_lift = lift
    room_id = current

func running_feet():
    if time<crowd_step_at or city.fire.clock-city.fire.last_shot>8.: return
    var nearest=12.*12.
    var feet=null
    for w in city.people.walkers:
        if not w.has("flee_until") or w.covered<.14: continue
        var d=w.at.distance_squared_to(city.focus)
        if d<nearest:
            nearest=d
            feet=w.at
    crowd_step_at=time+.24
    if feet!=null: cue("foot_concrete_"+str(1+floori(time*4.)%2),city.people.place(feet),.46)

func advance(dt):
    if muted: return
    time += dt
    update_walker()
    running_feet()
    # Zooming up for squad orders must not pull the listener away from the street.
    listener.position = Vector3(city.focus.x, city.camera_height + 1.5, city.focus.y)
    listener.rotation.y = city.camera.global_rotation.y
    dialogue_mix = move_toward(dialogue_mix, 1. if speaking else 0., dt / .22)
    interior_mix = move_toward(interior_mix, 1. if room_id != "" or speaking else 0., dt / .4)
    if city.running_test: return
    for group in buses:
        var row = BANK.data.buses[group]
        var gain = row.db + bus_trim + dialogue_mix * row.get("duck_convo_db", 0.)
        if absf(AudioServer.get_bus_volume_db(buses[group]) - gain) > .01:
            AudioServer.set_bus_volume_db(buses[group], gain)
    level(street, lerpf(.86, .23, interior_mix))
    level(room, .84 * interior_mix)
    var bot = city.runner.patrol
    patrol.position = Vector3(bot.at.x, .7, bot.at.y)
    var near = patrol.position.distance_squared_to(listener.position) < patrol.max_distance * patrol.max_distance
    level(patrol, (.60 if room_id == "" else .19) if near else 0.)
    traffic.advance(self, city.world.traffic.fleet, dt)

func silence():
    muted = true
    for node in get_children():
        if node is AudioStreamPlayer or node is AudioStreamPlayer3D: node.stop()
