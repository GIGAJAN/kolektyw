# Depot 6 station platform (#648): frame cost and pictures of the platform look (needs a real window, NOT --headless):
#   godot --path godot --resolution 1280x720 -s res://tools/depot6_station_perf.gd [-- shots=<folder>/<prefix>]
# Without "shots": per viewpoint, twice each, the look's lights OFF (window light hidden, lamp without shadow), ON, and ON with
# the hand torch: draw calls, triangles, average frame and GPU ms over 120 frames (vsync off).
# With "shots": saves <prefix>_<view>_off.png and _torch.png instead, with the picture settings of the game.
extends SceneTree

# name -> [eye position, yaw, pitch]
const PERF := {
	"station": [Vector3(0, 2.36, -3.3), 0.0, 0.0],
	"platform": [Vector3(20, 2.36, -3.3), 90.0, 0.0],
	"east_gate": [Vector3(31.5, 1.6, 33.0), 90.0, 0.0],
	"wagon_hall": [Vector3(-37.0, 1.8, 42.0), 90.0, 0.0],
}
const SHOTS := {
	"view1": [Vector3(21.5, 1.7, 0.4), 72.0, 2.0],
	"view2": [Vector3(17.2, 2.5, -2.4), 54.0, -4.0],
	"window": [Vector3(3.0, 2.46, -2.2), -60.0, -12.0],
	"brick_close": [Vector3(10.0, 2.36, -4.0), -20.0, 0.0],
	"slab_east": [Vector3(33.0, 2.46, -2.4), 78.0, -14.0],
	"back": [Vector3(17.0, 1.7, -21.0), 130.0, 2.0],
	"away": [Vector3(21.5, 1.7, 0.4), 252.0, 0.0],
	"east_gate": [Vector3(31.5, 1.6, 33.0), 90.0, 0.0],
	"moon_sky": [Vector3(31.5, 1.6, 33.0), 106.0, 14.0],
	"wagon_hall": [Vector3(-37.0, 1.8, 42.0), 90.0, -8.0],
	"loco_hall": [Vector3(-37.0, 1.8, 62.0), 90.0, -8.0],
}
const FRAMES := 120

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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
	if out != "":
		await _shots(out)
	else:
		await _perf()
	quit(0)

func _aim(v: Array, torch: bool) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	_scene.call("update_cells")

func _shots(out: String) -> void:
	for id: String in SHOTS:
		for torch in [false, true]:
			_aim(SHOTS[id], torch)
			for i in 20:
				await process_frame
			root.get_texture().get_image().save_png("%s_%s_%s.png" % [out, id, "torch" if torch else "off"])
	print("DEPOT6 STATION SHOTS OK")

func _lights(on: bool) -> void:
	for n in _scene.find_children("*", "SpotLight3D", true, false):
		if n.has_meta("station_window"):
			(n as Node3D).visible = on
		elif n.has_meta("platform_lamp"):
			(n as SpotLight3D).shadow_enabled = on

func _perf() -> void:
	print("%-9s | %-8s | %5s | %8s | %8s | %6s" % ["view", "look", "draws", "tris", "frame ms", "gpu ms"])
	for turn in 2:
		for id: String in PERF:
			for mode: String in ["off", "on", "on+torch"]:
				_lights(mode != "off")
				_aim(PERF[id], mode == "on+torch")
				for i in 40:
					await process_frame
				var gpu := 0.0
				var t0 := Time.get_ticks_usec()
				for i in FRAMES:
					await process_frame
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
				print("%-9s | %-8s | %5d | %8d | %8.2f | %6.2f" % [id, mode,
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
					(Time.get_ticks_usec() - t0) / 1000.0 / FRAMES, gpu / FRAMES])
