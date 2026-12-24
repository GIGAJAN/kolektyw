# Signal box, huts, platform furniture, wagon graveyard and trees of depot 6 (#713): pictures and frame cost (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_old_shots.gd -- shots=<folder>/<prefix> [only=<view,view>] [light=X] [ghost]
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_old_shots.gd          (cost and sparkle, two rounds per view; also with only=)
# Pictures: <prefix>_<view>.png as the game shows it, <prefix>_<view>_torch.png with the hand torch on.
# Sparkle: how much (0-255) the lower half of the picture changes when the eye moves 1 cm sideways: lower = calmer while walking.
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"box_out": [Vector3(-77.0, 1.7, -2.0), 45.0, 10.0],
	"box_down2": [Vector3(-86.9, 1.7, -8.8), 14.0, -4.0],
	"box_down": [Vector3(-85.2, 1.7, -9.2), 35.0, 2.0],
	"box_up": [Vector3(-85.3, 4.9, -9.0), 40.0, -8.0],
	"box_up2": [Vector3(-88.6, 4.9, -13.0), 215.0, -12.0],
	"box_roof": [Vector3(-81.0, 7.6, -5.0), 45.0, -14.0],
	"hut_out": [Vector3(59.2, 1.7, 26.4), -133.0, 2.0],
	"hut_in": [Vector3(64.6, 1.7, 32.6), 25.0, -6.0],
	"platform_edge": [Vector3(30.0, 2.4, -2.3), 100.0, -16.0],
	"bench": [Vector3(24.0, 2.3, -2.6), -30.0, -18.0],
	"yard_15m": [Vector3(40.0, 1.7, 112.0), -90.0, -2.0],
	"thicket_4m": [Vector3(57.5, 1.7, 127.4), 12.0, 0.0],
	# the wagon graveyard: its wrecks (depot6_wrecks.gd)
	"gy_over": [Vector3(38.5, 8.0, 111.5), -86.0, -17.0],
	"gy_west": [Vector3(42.0, 1.7, 103.2), -84.0, 0.0],
	"gy_derailed": [Vector3(65.2, 1.7, 104.4), -78.0, 3.0],
	"gy_through": [Vector3(46.4, 1.9, 101.6), 28.0, 4.0],
	"gy_open": [Vector3(57.5, 3.6, 102.2), 26.0, -20.0],
	"gy_loco": [Vector3(59.8, 2.3, 127.4), -57.0, 0.0],
	"gy_loco_back": [Vector3(84.6, 2.0, 116.4), 128.0, 2.0],
	"gy_tank": [Vector3(83.5, 1.7, 103.0), 155.0, 4.0],
	"gy_bare": [Vector3(88.0, 1.7, 103.2), -38.0, 2.0],
	"gy_flat": [Vector3(63.4, 2.2, 102.0), -42.0, -8.0],
	"gy_stack": [Vector3(53.2, 1.7, 105.6), 62.0, -12.0],
	"tree_5m": [Vector3(36.4, 1.7, 98.4), 0.0, 12.0],
}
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
	paused = true  # people and flickering lamps stand still
	for a in OS.get_cmdline_user_args():  # light=X: much more ambient light, to look for repeats and seams the night hides
		if a.begins_with("light="):
			for n in _scene.find_children("*", "WorldEnvironment", true, false):
				(n as WorldEnvironment).environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				(n as WorldEnvironment).environment.ambient_light_energy = float(a.substr(6))
				(n as WorldEnvironment).environment.fog_enabled = false
				(n as WorldEnvironment).environment.ambient_light_color = Palette.CONCRETE_LIGHT
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	if out == "":
		await _perf(only)
	else:
		for id: String in VIEWS:
			for torch: bool in [false, true]:
				var name := id + ("_torch" if torch else "")
				if only.is_empty() or name in only:
					_aim(VIEWS[id], torch)
					for i in 30:
						await process_frame
					root.get_texture().get_image().save_png("%s_%s.png" % [out, name])
	print("DEPOT6 OLD SHOTS OK")
	quit(0)

func _aim(v: Array, torch: bool, aside := 0.0) -> void:
	var player := _scene.get_node("Player") as Node3D
	var yaw := deg_to_rad(v[1])
	player.global_position = v[0] - Vector3(0, 1.7, 0) + Vector3(cos(yaw), 0, -sin(yaw)) * aside
	player.rotation = Vector3(0, yaw, 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	_scene.call("update_cells")

# Average change between two pictures of the lower half, read at every 3rd pixel.
func _change(a: Image, b: Image) -> float:
	var sum := 0.0
	var n := 0
	for y in range(a.get_height() / 2, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			sum += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance()) * 255.0
			n += 1
	return sum / n

func _perf(only: PackedStringArray) -> void:
	var frames := FRAMES if only.is_empty() else 30
	print("%-9s | %5s | %8s | %8s | %6s | %7s" % ["view", "draws", "tris", "frame ms", "gpu ms", "sparkle"])
	for turn in 2:
		for id: String in VIEWS:
			if not only.is_empty() and id not in only:
				continue
			_aim(VIEWS[id], false)
			for i in 40:
				await process_frame
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for i in frames:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
			var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var one := root.get_texture().get_image()
			_aim(VIEWS[id], false, 0.01)
			for i in 5:
				await process_frame
			print("%-9s | %5d | %8d | %8.2f | %6.2f | %7.2f" % [id, draws, tris, ms, gpu / frames, _change(one, root.get_texture().get_image())])
