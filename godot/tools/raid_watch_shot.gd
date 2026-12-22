# Screenshots of the raid's time on the wristwatch (#676), in depot 6 at night, one after another in one run:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/raid_watch_shot.gd -- <folder> [retro=off]
# down: a raid with the arm down (nothing about the time on the screen); up: the key held with 14:32 left; last-minute: it came up by
# itself at 60 s; last-seconds: at 10 s; torch-off: 14:32 with the torch off. Prints frame times and what is drawn, arm down and up.
extends SceneTree

const NightGate := preload("res://scripts/night_gate.gd")

var _dir := ""
var _retro := true
var _run_: Node
var _gs: Node

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "retro=off":
			_retro = false
		else:
			_dir = a
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	_gs = root.get_node("GameState")
	_gs.state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", _retro)
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)  # the real mouse must not turn the camera
	_run_ = scene.get_node("RaidRun")
	for g in get_nodes_in_group("guard"):   # nobody interrupts the picture
		g.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(33, 0.02, 24.0)
	player.rotation.y = PI - 0.15
	player.reset_physics_interpolation()
	await _wait(60)
	_left(872.0)
	await _shot("down", 60)
	Input.action_press("watch")
	await _wait(50)
	_left(872.0)
	await _shot("up", 2)
	(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = false
	await _wait(30)
	_left(872.0)
	await _shot("torch-off", 2)
	(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = true
	Input.action_release("watch")
	await _wait(50)
	for a: Array in [["last-minute", 60.0, 48.0], ["last-seconds", 10.0, 7.0]]:
		_left(a[1])
		while _run_.watch.view.k < 1.0:   # by time, not by frames: it goes down again after a few seconds
			await process_frame
		_left(a[2])
		await _shot(a[0], 2)
	quit(0)

# The dawn comes in so many seconds (the depot is a night place), and the raid's timer agrees.
func _left(seconds: float) -> void:
	var at: float = _run_.dawn_deadline - seconds * 0.75
	_gs.state["day"] = int(at / 1440.0)
	_gs.state["minutes"] = fposmod(at, 1440.0)
	_run_.remaining = seconds + 1.0

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(id: String, wait: int) -> void:
	await _wait(wait)
	var path := _dir.path_join("%s.png" % id)
	root.get_texture().get_image().save_png(path)
	print("SHOT %s left %.1f hands %s | %.1f ms, %d draw calls, %d triangles" % [path, _run_.time_left(), _run_.watch.view.watch.reads(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
