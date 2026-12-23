# Depot 6 tracks and rolling stock from photos (#699): pictures, frame cost and sparkle (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_rolling_shots.gd -- shots=<folder>/<prefix> [only=<view,view>] [light=X]
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_rolling_shots.gd          (cost and sparkle, two rounds per view; also with only=)
# Pictures: <prefix>_<view>.png with the picture settings of the game, and <prefix>_<view>_torch.png with the hand torch on.
# Sparkle: how much (0-255) the lower half of the picture changes when the eye moves 1 cm sideways: lower = calmer while walking.
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"along": [Vector3(34.0, 1.7, 9.6), 90.0, -14.0],
	"down": [Vector3(20.0, 2.0, 0.0), 0.0, -89.0],
	"bed_walk": [Vector3(58.0, 1.7, 98.0), -90.0, -14.0],  # the uneven ballast (#898): walking between the rails
	"bed_main": [Vector3(97.0, 1.7, 0.0), -90.0, -14.0],  # the main track, out through the edge of the map
	"bed_low": [Vector3(90.0, 0.45, 2.3), 35.0, -14.0],  # low and close across the shoulder
	"points": [Vector3(62.0, 1.7, 1.2), -90.0, -16.0],
	"wagon_6m": [Vector3(17.5, 1.7, 24.6), 0.0, 4.0],
	"steel_6m": [Vector3(3.0, 1.7, 24.6), 0.0, 4.0],
	"steel_close": [Vector3(4.6, 1.7, 20.1), 0.0, 8.0],
	"steel_other": [Vector3(83.0, 3.4, 18.6), 180.0, -4.0],
	"row_mixed": [Vector3(9.2, 1.7, 25.2), 0.0, 5.0],
	"wagon_close": [Vector3(18.5, 1.7, 20.1), 0.0, 4.0],
	"door_2m": [Vector3(16.5, 1.9, 20.5), 0.0, 14.0],
	"door_rail": [Vector3(17.1, 2.6, 20.1), 20.0, 26.0],
	"open_6m": [Vector3(-57.0, 1.7, 40.3), 0.0, 4.0],
	"shunter_shed": [Vector3(81.5, 1.8, -20.6), 153.0, 4.0],
	"shunter_plate": [Vector3(79.6, 1.8, -17.4), 176.0, 10.0],
	"graveyard": [Vector3(66.0, 1.7, 113.5), 20.0, 2.0],
	"wagon_end": [Vector3(28.0, 1.7, 18.5), 70.0, 4.0],
	"row_20m": [Vector3(9.0, 1.7, 38.0), 0.0, 1.0],
	"open": [Vector3(66.0, 4.2, 18.5), 197.0, -14.0],
	"coach": [Vector3(-52.0, 1.7, 38.6), 160.0, 6.0],
	"shunter_8m": [Vector3(-59.5, 1.8, 57.6), -112.0, 2.0],
	"tank_siding": [Vector3(37.0, 1.7, 29.0), 0.0, 1.0],
	"tank_near": [Vector3(26.5, 1.7, 22.5), -52.0, 6.0],
	"t4_row": [Vector3(-35.6, 1.8, 45.0), 113.0, 2.0],
	"vl10_8m": [Vector3(-66.0, 1.8, 59.5), 157.0, 4.0],
	"vl10_front": [Vector3(-83.0, 1.8, 65.0), -112.0, 3.0],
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
	print("DEPOT6 ROLLING SHOTS OK")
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
			for i in FRAMES:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
			var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var one := root.get_texture().get_image()
			_aim(VIEWS[id], false, 0.01)
			for i in 5:
				await process_frame
			print("%-9s | %5d | %8d | %8.2f | %6.2f | %7.2f" % [id, draws, tris, ms, gpu / FRAMES, _change(one, root.get_texture().get_image())])
