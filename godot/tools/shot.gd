# Takes a screenshot of a place (needs a real window, NOT --headless), for comparing with the JS game.
#   godot --path godot -s res://tools/shot.gd -- <scene id> <out.png> [frames] [x y z yaw_deg pitch_deg] [stage=N]
# stage=N (plots): the elevator build site at stage 0..6 (it can stand anywhere in the argument list).
# open=map (cellar): standing at the wall map, with the torch on place <id> (e.g. open=map:building).
# day=N, seed=N: that game day and world seed, set before the place is built (e.g. the traces at depot 6's heat node,
# #1120; tools/heat_traces_days.gd says which day shows what). The person's save is not written.
# clock=M: the world clock at M minutes after midnight (e.g. clock=1260: 21:00, the depot can be reached).
# torch=off: the hand torch is switched off (for moonlight and window checks, #579).
# burn=F (cellar): the barrel stove frozen at work fraction F (0..1), burn=done: just finished (#682).
# heat=N or heat=N:T (cellar): Heat at N, the neighbours' signs frozen T seconds into their level (default 3, #683).
# raid=T (cellar): a militia raid T seconds after the first knock; raid=lying: the protocol on the floor, raid=read: read close up.
# ambient=X: ambient light energy for reading dark surfaces (only the screenshot, the scene file is untouched).
# Without a position it keeps the spawn of the scene. Handy while tuning looks (fog, sky, retro pass).
# Also prints one PERF line (draw calls, primitives, texture memory, frame times averaged over the last 30 frames):
# use a longer wait (e.g. 90) and --disable-vsync when comparing before/after.
extends SceneTree

var _frames := 0
var _wait := 30
var _out := ""
var _map := false  # open the wall map once the scene is ready (first frame)
var _map_pin := ""
var _heat := ""
var _raid := ""
var _scene: Node
var _cpu_ms := 0.0
var _gpu_ms := 0.0
var _n := 0
var _t0 := 0

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	var stage := -1
	var open_map := ""
	var ambient := -1.0
	var torch_off := false
	var burn := ""
	for arg in a.duplicate():
		if String(arg) == "torch=off":
			torch_off = true
			a.erase(arg)
			continue
		if String(arg).begins_with("day=") or String(arg).begins_with("seed="):
			var gs := root.get_node("GameState")
			gs.save_path = "user://shot_save.json"
			gs.state["day" if String(arg).begins_with("day=") else "worldSeed"] = int(String(arg).get_slice("=", 1))
			a.erase(arg)
			continue
		if String(arg).begins_with("clock="):
			root.get_node("GameState").state["minutes"] = float(String(arg).substr(6))
			a.erase(arg)
			continue
		if String(arg).begins_with("burn="):
			burn = String(arg).substr(5)
			a.erase(arg)
			continue
		if String(arg).begins_with("heat="):
			_heat = String(arg).substr(5)
			root.get_node("GameState").state["heat"] = float(_heat.get_slice(":", 0))
			a.erase(arg)
			continue
		if String(arg).begins_with("raid="):
			_raid = String(arg).substr(5)
			a.erase(arg)
			continue
		if String(arg).begins_with("ambient="):
			ambient = float(String(arg).substr(8))
			a.erase(arg)
			continue
		if String(arg).begins_with("stage="):
			stage = int(String(arg).substr(6))
			a.erase(arg)
		elif String(arg).begins_with("open=map"):
			open_map = String(arg).substr(9)
			a.erase(arg)
	# Only the place we ask for: no title screen and no saved place loaded behind it (it would skew the PERF numbers).
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var scene := (load("res://scenes/places/%s.tscn" % a[0]) as PackedScene).instantiate()
	_out = a[1]
	if a.size() > 2:
		_wait = int(a[2])
	root.add_child(scene)
	if ambient >= 0.0:
		for n in scene.find_children("*", "WorldEnvironment", true, false):
			(n as WorldEnvironment).environment.ambient_light_energy = ambient
	if stage >= 0 and scene.has_node("ElevatorSite"):
		scene.get_node("ElevatorSite").call("set_stage", stage)
	if burn != "":
		var stove := scene.get_node("Stove")
		stove.ready.connect(func() -> void:
			stove.fire.hold(1.0 if burn == "done" else float(burn), burn == "done")
			stove.get("_it").set("enabled", burn == "done"))
	_map = "open=map" in OS.get_cmdline_user_args() or open_map != ""
	_map_pin = open_map
	_scene = scene
	if _map:  # the map marks where you are by the current scene
		current_scene = scene
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var player := scene.get_node("Player") as Node3D
	if torch_off:
		(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = false
	player.set_process_input(false)  # the real mouse must not turn the camera (the PERF numbers would differ run to run)
	if a.size() > 7:
		player.position = Vector3(float(a[3]), float(a[4]), float(a[5]))
		player.rotation.y = deg_to_rad(float(a[6]))
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(a[7]))

func _process(_d: float) -> bool:
	_frames += 1
	if _map and _frames == 2:
		var board := _scene.get_node("MapBoard")
		board.call("open", true)
		(board.get("_view") as Node).set_process_input(false)  # the real mouse must not move the torch
		if _map_pin != "":
			board.call("_select", _map_pin)
	if _heat != "" and _frames == 3:
		_scene.get_node("PoliceRaid").signs.hold(float(_heat.get_slice(":", 1)) if ":" in _heat else 3.0)
	if _raid != "" and _frames == 3:
		_play_raid()
	if _frames > _wait - 30 and _frames <= _wait:
		_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if _n == 0:
			_t0 = Time.get_ticks_usec()
		_n += 1
	if _frames == _wait:
		print("PERF draw_calls=%d primitives=%d objects=%d tex_mem_mb=%.1f video_mem_mb=%.1f render_cpu_ms=%.2f render_gpu_ms=%.2f frame_ms=%.2f" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, _cpu_ms / maxi(_n, 1), _gpu_ms / maxi(_n, 1),
			(Time.get_ticks_usec() - _t0) / 1000.0 / maxi(_n, 1)])
		var img := root.get_texture().get_image()
		img.save_png(_out)
		print("SHOT saved %s (%dx%d)" % [_out, img.get_width(), img.get_height()])
		quit(0)
	return false

# A raid on a well-filled stash, run by hand up to the asked moment.
func _play_raid() -> void:
	var gs := root.get_node("GameState")
	gs.state["heat"] = 90.0
	gs.state["inventory"] = [{"item": "extension_cord", "count": 8}, {"item": "power_cable_copper", "count": 5}, {"item": "old_radio", "count": 3}]
	gs.state["metals"] = {"copper_burnt": 14.0, "aluminium": 6.5, "lead": 3.0}
	var raid := _scene.get_node("PoliceRaid")
	var player := _scene.get_node("Player") as Node3D
	var head := player.get_node("Head") as Node3D
	var stood := [player.transform, head.rotation]
	raid.begin()
	raid.set_process(false)
	var seconds := float(_raid) if _raid.is_valid_float() else 60.0
	for i in int(seconds / 0.05):
		if raid.protocol.reading:
			break
		raid.tick(0.05)
	if _raid == "read":
		raid.protocol.set("_k", 1.0)
	elif _raid == "lying":
		raid.close()
		player.transform = stood[0]
		head.rotation = stood[1]
