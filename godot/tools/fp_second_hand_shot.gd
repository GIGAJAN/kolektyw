# Screenshots of the second hand (#837) in one place, all from the same spot in one run: every thing used from the bag, held and in the
# middle of its motion, and every throwable at rest, drawn back and just after letting go. With the real keys and the real rules.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/fp_second_hand_shot.gd -- <folder> <place> [retro=off] [at=x,y,z,yaw,pitch] [only=bandage,stone]
# Needs a window (not --headless).
extends SceneTree

const USED := {"bandage": [0.4, 1.0, 1.6, 2.2], "dressing": [0.4, 1.3, 2.2, 3.0], "splint": [0.5, 1.3, 2.1, 3.0], "vodka": [0.4, 1.0, 1.8, 2.7]}   # seconds
const THROWN := ["stone", "sausage", "bottle", "tin_can"]
var _a: PackedStringArray

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_a[0], _a[1], what])
	print("SHOT %s %s draw_calls=%d primitives=%d" % [_a[1], what, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func _run() -> void:
	_a = OS.get_cmdline_user_args()
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", not "retro=off" in _a)
	var scene := (load("res://scenes/places/%s.tscn" % _a[1]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)   # the real mouse must not turn the camera
	var only: PackedStringArray = []
	for arg in _a:
		if arg.begins_with("at="):
			var n := arg.substr(3).split_floats(",")
			player.position = Vector3(n[0], n[1], n[2])
			player.rotation.y = deg_to_rad(n[3])
			(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])
		if arg.begins_with("only="):
			only = arg.substr(5).split(",")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(60)
	await _snap("none")
	var health := player.get_node("Health")
	for id: String in USED:
		if not only.is_empty() and not id in only:
			continue
		gs.state["health"] = {"legs": 10.0, "arms": 40.0}
		gs.state["bag"].clear()
		gs.bag_add(id)
		if not health.start_use(id):
			print("cannot use ", id)
			continue
		var at := 0.0
		for t: float in USED[id]:
			await _frames(roundi((t - at) * 60.0))
			at = t
			await _snap("%s_%d" % [id, USED[id].find(t)])
		health.cancel_use()
		await _frames(40)
	for id: String in THROWN:
		if not only.is_empty() and not id in only:
			continue
		gs.state["bag"].clear()
		gs.bag_add(id)
		gs.state["throwKind"] = id
		Input.action_press("throw")
		await _frames(16)
		await _snap(id + "_0rest")
		await _frames(64)
		await _snap(id + "_1drawn")
		Input.action_release("throw")
		await _frames(5)
		await _snap(id + "_2release")
		await _frames(4)
		await _snap(id + "_3open")
		await _frames(60)
	quit()
