# Frame time and real draw calls of depot 6 with four guards, two and none (#594, #1105). Needs a real window (NOT --headless), vsync off:
#   godot --path godot --disable-vsync -s res://tools/guard_frame_time.gd
# Three viewpoints: all guards farther than 65 m (past the fog), guard A ~19 m away, and the second pair (C, D) ~19 m away.
# The count is the "count" of data/depot6/guards.json, changed in memory only. The guards stand still on fixed spots and have
# no brain (so they do not react to the camera and all runs look the same); A and B get a dog.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const WARMUP := 120
const FRAMES := 600
const COUNTS := [4, 2, 0]
const PASSES := 3   # the counts alternate, the figures are the mean: it evens out drift of the machine
const SPOTS := [Vector3(12.0, 0.0, 32.0), Vector3(-91.0, 0.0, 64.0), Vector3(67.0, 0.0, -34.0), Vector3(63.0, 0.0, -34.0)]   # guards A to D
# name, camera x, z, yaw degrees (90 looks -x, west: both guards are in front)
const VIEWS := [["all guards > 65 m", 81.0, 32.0, 90.0], ["guard at ~19 m", 31.0, 32.0, 90.0], ["pair at ~19 m", 86.0, -34.0, 90.0]]

var _res := {}   # "view|count" -> [ms sum, draws, 3D draws]

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_run()

func _run() -> void:
	for p in PASSES:
		for n in COUNTS:
			await _measure(n)
	print("%-20s | %-6s | %9s | %6s | %8s" % ["viewpoint", "guards", "frame ms", "draws", "3D draws"])
	for v in VIEWS:
		for n in COUNTS:
			var r: Array = _res["%s|%s" % [v[0], n]]
			print("%-20s | %-6d | %9.3f | %6d | %8d" % [v[0], n, r[0] / PASSES, r[1], r[2]])
	quit()

func _measure(count: int) -> void:
	var cfg := GameData.load_data("depot6/guards")
	cfg["enabled"] = count > 0
	cfg["count"] = count
	cfg["brain"] = false
	Depot6Guards.dog_chance_override = 1.0
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	# Our camera from the very first frame: the range switch has hysteresis, so if the player's camera at the east gate drew
	# while the guards were being spawned (and not in the "off" run), zones in the margin would stay drawn in one run only.
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 1000.0
	root.add_child(cam)
	cam.global_position = Vector3(VIEWS[0][1], 1.6, VIEWS[0][2])
	cam.rotation = Vector3(0.0, deg_to_rad(float(VIEWS[0][3])), 0.0)
	cam.make_current()
	while not scene.guards.done:
		await physics_frame
	for i in scene.guards.guards.size():
		var g: GuardPatrol = scene.guards.guards[i]
		g.drive_enabled = false
		g.stop()
		g.global_position = SPOTS[i] + Vector3(0.0, 0.1, 0.0)
		g.rotation.y = -PI / 2.0   # facing east, toward the camera
	for d in scene.guards.dogs:
		d.global_position = d.guard.global_position + Vector3(0.0, 0.0, 1.0)
	var player := scene.get_node("Player") as Node3D
	player.visible = false   # his hand torch is not part of the question
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for v in VIEWS:
		cam.global_position = Vector3(v[1], 1.6, v[2])
		cam.rotation = Vector3(0.0, deg_to_rad(float(v[3])), 0.0)
		player.global_position = Vector3(v[1], 0.02, v[2])
		if scene.has_method("update_cells"):
			scene.call("update_cells")
		for i in WARMUP:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in FRAMES:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
		# total = what the HUD adds too; 3D = the world with its shadow passes, the part the guards can cost
		var draws := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		var draws_3d := 0
		for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			draws_3d += RenderingServer.viewport_get_render_info(root.get_viewport_rid(), t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var key := "%s|%s" % [v[0], count]
		var old: Array = _res.get(key, [0.0, 0, 0])
		_res[key] = [old[0] + ms, draws, draws_3d]
	cam.queue_free()
	scene.queue_free()
	await process_frame
	await process_frame
