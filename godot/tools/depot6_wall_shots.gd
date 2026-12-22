# Depot 6 hall walls from our own photos (#660): pictures and frame cost of the west gables (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_wall_shots.gd -- shots=<folder>/<prefix> [only=<view,view>]
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_wall_shots.gd          (cost: two rounds per view)
# Pictures: <prefix>_<view>.png with the picture settings of the game; views ending in "_torch" have the hand torch on.
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"wag_20m": [Vector3(-96.6, 1.7, 24.2), 205.0, 7.0],
	"wag_8m": [Vector3(-96.0, 1.7, 41.4), -90.0, 10.0],
	"wag_2m": [Vector3(-90.1, 1.7, 42.6), -90.0, 4.0],
	"wag_side": [Vector3(-93.0, 1.7, 47.6), -140.0, 8.0],
	"lok_12m": [Vector3(-96.2, 1.7, 56.5), -128.0, 8.0],
	"lok_8m": [Vector3(-96.0, 1.7, 67.4), -90.0, 10.0],
}
const TORCH := ["wag_8m", "wag_2m", "lok_12m", "lok_8m"]
const PERF := ["wag_20m", "wag_8m"]
# Moonlit pieces of the wagon hall gable between its pilasters and pipes, away from the lamp: z from, z to, y from, y to. Printed as
# picture corners, for measuring how evenly bright the wall is (#660).
const PATCHES := {"wag_20m": [[32.2, 33.9, 1.0, 8.8], [35.1, 36.3, 1.0, 8.8]], "wag_8m": [[32.2, 33.9, 1.0, 8.8], [35.1, 36.3, 1.0, 8.8], [47.8, 51.8, 1.0, 8.8]]}
const FRAMES := 200

var _scene: Node3D

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	var player := _scene.get_node("Player")
	player.set_process_input(false)
	player.set_physics_process(false)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 60:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	if out == "":
		await _perf()
	else:
		for id: String in VIEWS:
			for torch: bool in ([false, true] if id in TORCH else [false]):
				var name := id + ("_torch" if torch else "")
				if only.is_empty() or name in only:
					_aim(VIEWS[id], torch)
					for i in 60:
						await process_frame
					if id in PATCHES and not torch:
						_print_patches(id)
					root.get_texture().get_image().save_png("%s_%s.png" % [out, name])
	print("DEPOT6 WALL SHOTS OK")
	quit(0)

func _print_patches(id: String) -> void:
	var cam := root.get_camera_3d()
	for q: Array in PATCHES[id]:
		var c := [Vector2(q[0], q[2]), Vector2(q[1], q[2]), Vector2(q[1], q[3]), Vector2(q[0], q[3])]
		print("PATCH %s %s" % [id, " ".join(c.map(func(p: Vector2) -> String: var u := cam.unproject_position(Vector3(-88.0, p.y, p.x)); return "%.0f,%.0f" % [u.x, u.y]))])

func _aim(v: Array, torch: bool) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	_scene.call("update_cells")

func _perf() -> void:
	print("%-9s | %5s | %8s | %8s | %6s" % ["view", "draws", "tris", "frame ms", "gpu ms"])
	for turn in 2:
		for id: String in PERF:
			_aim(VIEWS[id], false)
			for i in 40:
				await process_frame
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for i in FRAMES:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			print("%-9s | %5d | %8d | %8.2f | %6.2f" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES, gpu / FRAMES])
