extends Node3D

const WARM := 60
const SAMPLES := 300
var scenario := "district"
var output := ""
var ready_path := ""
var screenshot := ""
var lens := Camera3D.new()
var block: ArrayMesh
var person: ArrayMesh
var crowd := MultiMesh.new()
var transforms := PackedFloat32Array()
var contacts := PackedInt32Array()
var district := {}
var radius := 3
var centre := 0
var frame := 0
var previous := 0
var times := PackedFloat64Array()
var gpu_ms := PackedFloat64Array()
var step_ms := PackedFloat64Array()
var page_frames := PackedInt32Array()

func read_mesh(input: FileAccess, finish: Material) -> ArrayMesh:
	var nv := input.get_32()
	var ni := input.get_32()
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	points.resize(nv)
	colors.resize(nv)
	indices.resize(ni)
	for i in nv:
		points[i] = Vector3(input.get_float(), input.get_float(), input.get_float())
		colors[i] = Color8(input.get_8(), input.get_8(), input.get_8(), input.get_8())
	for i in ni:
		indices[i] = input.get_32()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, finish)
	return mesh

func add_column(x: int) -> void:
	for z in range(-radius, radius + 1):
		var node := MeshInstance3D.new()
		node.mesh = block
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = Vector3(x * 26, 0, z * 26)
		add_child(node)
		district[Vector2i(x, z)] = node

func page(next: int) -> void:
	for z in range(-radius, radius + 1):
		var key := Vector2i(centre - radius, z)
		var old: MeshInstance3D = district[key]
		old.hide()
		old.queue_free()
		district.erase(key)
	add_column(next + radius)
	centre = next
	page_frames.append(frame)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		match args[i]:
			"-cityCase": scenario = args[i + 1]
			"-cityOutput": output = args[i + 1]
			"-cityReady": ready_path = args[i + 1]
			"-cityShot": screenshot = args[i + 1]
	var small := scenario == "district"
	var streaming := scenario == "crossing"
	radius = 3 if small or streaming else 6
	contacts.resize(4096 if small else (65536 if streaming else 32768))
	for i in contacts.size():
		contacts[i] = (i * 13 + 11) & 1023
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var input := FileAccess.open("res://city.bytes", FileAccess.READ)
	if input == null or input.get_buffer(4).get_string_from_ascii() != "SBC1":
		push_error("Invalid city mesh pack")
		get_tree().quit(1)
		return
	block = read_mesh(input, mat)
	person = read_mesh(input, mat)
	lens.fov = 52
	lens.near = 0.15
	lens.far = 120
	add_child(lens)
	for x in range(-radius, radius + 1):
		add_column(x)
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = person
	crowd.instance_count = 128 if small else 512
	var people := MultiMeshInstance3D.new()
	people.multimesh = crowd
	people.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(people)
	transforms.resize(crowd.instance_count * 12)
	for i in crowd.instance_count:
		for index in [0, 5, 10]:
			transforms[i * 12 + index] = 1
	times.resize(SAMPLES)
	gpu_ms.resize(SAMPLES)
	step_ms.resize(SAMPLES)
	Engine.max_fps = 60
	if DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func step_city() -> void:
	var streaming := scenario == "crossing"
	var x := frame * 0.38 if streaming else sin(frame * 0.017) * 11
	var z := sin(frame * 0.013) * 6
	var next := floori(x / 26)
	if streaming and next != centre:
		page(next)
	var target := Vector3(x, 1.05, z)
	var pitch := deg_to_rad(22.05)
	var yaw := deg_to_rad(13.11)
	lens.position = target + 27 * Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	lens.look_at(target)
	if frame % 6 == 0:
		@warning_ignore("integer_division")
		var tick := frame / 6
		for i in range(tick % 16, contacts.size(), 16):
			contacts[i] = (contacts[i] + contacts[(i * 37 + 17) & (contacts.size() - 1)] + 7) & 1023
	for i in crowd.instance_count:
		transforms[i * 12 + 3] = ((frame * 2 + i * 37) % 480) * 0.20 - 48 + centre * 26
		@warning_ignore("integer_division")
		var cz := (i % 5 - 2) * 26 + 11.4 + (i / 5 % 5) * 0.48
		transforms[i * 12 + 11] = cz
	crowd.buffer = transforms

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if frame > WARM:
		times[frame - WARM - 1] = (now - previous) / 1000.0
		gpu_ms[frame - WARM - 1] = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	previous = now
	if frame == WARM + SAMPLES:
		var checksum := 0
		for value in contacts:
			checksum += value
		var size := get_window().size
		var result := {
			"engine": "Godot " + str(Engine.get_version_info().string),
			"device": RenderingServer.get_video_adapter_name(),
			"api": RenderingServer.get_current_rendering_driver_name(),
			"scenario": scenario, "width": size.x, "height": size.y,
			"blockCount": district.size(), "localPeople": crowd.instance_count, "residents": contacts.size(),
			"checksum": checksum, "pageTurns": page_frames.size(), "pagingFrames": page_frames,
			"blockTriangles": block.surface_get_array_index_len(0) / 3,
			"personTriangles": person.surface_get_array_index_len(0) / 3,
			"instancing": true, "frameMs": times, "gpuMs": gpu_ms, "stepMs": step_ms}
		FileAccess.open(output, FileAccess.WRITE).store_string(JSON.stringify(result))
		set_process(false)
		get_tree().quit()
		return
	var start := Time.get_ticks_usec()
	step_city()
	if frame >= WARM:
		step_ms[frame - WARM] = (Time.get_ticks_usec() - start) / 1000.0
	if screenshot != "" and frame == 30:
		RenderingServer.frame_post_draw.connect(capture, CONNECT_ONE_SHOT)
	if ready_path != "":
		FileAccess.open(ready_path, FileAccess.WRITE).store_string("ready")
		set_process(false)
		get_tree().quit()
	frame += 1

func capture() -> void:
	get_viewport().get_texture().get_image().save_png(screenshot)
