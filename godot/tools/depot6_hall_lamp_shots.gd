# Hanging lamps of the depot 6 wagon hall (#637): pictures without the torch and the cost of the lamps (needs a real window, NOT --headless):
#   python godot/tools/quiet.py --resolution 1920x1080 -s res://tools/depot6_hall_lamp_shots.gd -- shots=<folder>/<prefix> [only=<view,view>]
#   python godot/tools/quiet.py --resolution 1920x1080 -s res://tools/depot6_hall_lamp_shots.gd         (cost, two rounds per view)
# Cost columns as in depot6_lamp_shots.gd; "worst" = the draws of a frame in which every hall lamp redraws its shadows. Also prints the
# player's light and visibility (the WIDOCZNOŚĆ bar) standing under a lamp and in the dark between two. The stuttering lamp is held lit.
# "off" switches the lamps off, to see what the rest of the light does.
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"length": [Vector3(-35.2, 1.7, 49.0), 90.0, 0.0],
	"under": [Vector3(-34.9, 1.7, 47.9), 52.0, -13.0],
	"between": [Vector3(-46.0, 1.7, 49.0), 90.0, 0.0],
	"wagon": [Vector3(-35.3, 1.7, 37.4), 145.0, -8.0],
	"wagon_b": [Vector3(-81.5, 1.7, 48.5), 60.0, -4.0],
	"wagon_c": [Vector3(-86.8, 1.7, 33.6), -115.0, -4.0],
	"wagon_d": [Vector3(-84.2, 1.7, 49.2), -28.0, -8.0],
	"mid": [Vector3(-62.5, 1.7, 48.6), 108.0, -4.0],
	"walkway": [Vector3(-42.0, 5.5, 45.6), 90.0, -8.0],
	"flicker": [Vector3(-60.0, 5.5, 38.6), -90.0, -12.0],
	"door": [Vector3(-64.0, 1.7, 49.4), -112.0, -4.0],
}
const PERF := ["length", "between", "wagon"]
const STAND := {"under the east lamp": Vector3(-36.6, 0.0, 47.2), "between two lamps": Vector3(-52.0, 0.0, 49.0)}
const FRAMES := 60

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
	for i in 40:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	for l in _scene.find_children("*", "", true, false):
		if l is Depot6LampFlicker:
			l.set_process(false)
			l.call("_set_on", true)
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a == "off":
			for l: Light3D in _lamps():
				l.visible = false
	if out == "":
		await _stealth(player)
		paused = true  # people stand still, so before and after can be compared
		await _perf()
	else:
		paused = true
		for id: String in VIEWS:
			if only.is_empty() or id in only:
				_aim(VIEWS[id])
				for i in 12:
					await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 HALL LAMP SHOTS OK")
	quit(0)

func _aim(v: Array) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = false
	_scene.call("update_cells")

func _lamps() -> Array:
	return _scene.find_children("*", "Light3D", true, false).filter(func(l): return l.has_meta("hall_lamp"))

func _stealth(player: Node) -> void:
	var sense: Node = player.find_children("*", "", true, false).filter(func(n): return n.get("lamps_near") != null and n.get("visibility") != null)[0]
	for id: String in STAND:
		_aim([STAND[id] + Vector3(0, 1.7, 0), 90.0, 0.0])
		for i in 40:
			await physics_frame
		print("%s: light %.2f, WIDOCZNOSC %.2f, lamps on you %d" % [id, sense.get("ambient"), sense.get("visibility"), sense.get("lamps_near")])

func _perf() -> void:
	print("%-8s | %5s | %5s | %8s | %8s | %6s" % ["view", "draws", "worst", "tris", "frame ms", "gpu ms"])
	for turn in 2:
		for id: String in PERF:
			_aim(VIEWS[id])
			for i in 15:
				await process_frame
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for i in FRAMES:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
			var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var worst := 0.0
			for i in 4:
				for l: Light3D in _lamps():
					l.position.y += 0.001 if i % 2 == 0 else -0.001
				await process_frame
				worst = maxf(worst, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			print("%-8s | %5d | %5d | %8d | %8.2f | %6.2f" % [id, draws, worst, tris, ms, gpu / FRAMES])
