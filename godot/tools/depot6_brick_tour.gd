# Depot 6 photo brick on every outer wall (#691): pictures and frame cost (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_brick_tour.gd -- shots=<folder>/<prefix> [only=<view,view>] [bright]
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_brick_tour.gd          (cost at the viewpoints of test/depot6_perf.gd)
# "bright" adds a plain white light for checking seams and corners; it is not how the game looks.
extends SceneTree

const Perf := preload("res://test/depot6_perf.gd")
# name -> [eye position, point looked at]; names ending in "_torch" have the hand torch on
const VIEWS := {
	"hall_row": [Vector3(-96, 1.7, 13), Vector3(-86, 4.5, 28)],
	"loco_shed": [Vector3(46, 1.7, 0), Vector3(62, 3.5, -11)],
	"forge": [Vector3(-15, 1.7, 98), Vector3(-26, 3.5, 88)],
	"foundry": [Vector3(-55, 1.7, 151), Vector3(-41, 7.5, 138)],
	"passage": [Vector3(-32, 1.7, 104), Vector3(-60, 4.0, 103)],
	"chimney": [Vector3(-13, 1.7, 68), Vector3(3, 10, 82)],
	"cupola": [Vector3(-8, 1.7, 146), Vector3(-24, 11, 130)],
	"water_tower": [Vector3(-64, 1.7, -6), Vector3(-50, 6, -17)],
	"corner": [Vector3(-92, 1.7, 18.5), Vector3(-87.5, 3.2, 23.5)],
	"shed_back": [Vector3(63, 1.7, -36), Vector3(74, 3.5, -22)],
	"annex_roof": [Vector3(-96, 1.7, 110), Vector3(-86, 6.0, 97)],
	"boiler": [Vector3(13, 1.7, 73), Vector3(4, 2.5, 81)],
	"warehouse": [Vector3(62, 1.7, 52), Vector3(76, 3, 36)],
	"corner_ne": [Vector3(-37, 1.7, 105.5), Vector3(-42, 3.0, 100.2)],
	"corner_se": [Vector3(-28, 1.7, 17), Vector3(-34, 3.5, 23)],
	"signal_box": [Vector3(-78, 1.7, -2), Vector3(-87, 3.5, -11)],
	"guard_hut": [Vector3(43, 1.7, -3), Vector3(36, 1.7, -10)],
	"passage_torch": [Vector3(-47.5, 1.7, 104.5), Vector3(-53, 2.6, 100.2)],
	"corner_torch": [Vector3(-90.5, 1.7, 20.5), Vector3(-87.8, 2.2, 23.2)],
	"shed_torch": [Vector3(52, 1.7, -5.5), Vector3(56.5, 2.4, -10)],
	"forge_torch": [Vector3(-20.5, 1.7, 94.5), Vector3(-24.5, 2.4, 90.7)],
}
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
		elif a == "bright":
			var sun := DirectionalLight3D.new()
			sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-30), 0)
			root.add_child(sun)
			var fill := DirectionalLight3D.new()
			fill.rotation = Vector3(deg_to_rad(-20), deg_to_rad(140), 0)
			root.add_child(fill)
	if out == "":
		await _perf()
	else:
		for id: String in VIEWS:
			if only.is_empty() or id in only:
				var eye: Vector3 = VIEWS[id][0]
				var d: Vector3 = (VIEWS[id][1] - eye).normalized()
				_aim(eye, rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(asin(d.y)), id.ends_with("_torch"))
				for i in 40:
					await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 BRICK TOUR OK")
	quit(0)

func _aim(eye: Vector3, yaw: float, pitch: float, torch: bool) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = eye - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(yaw), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(pitch), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	_scene.call("update_cells")

func _perf() -> void:
	print("%-32s | %5s | %8s | %6s" % ["view", "draws", "tris", "gpu ms"])
	for vp: Array in Perf.VIEWPOINTS:
		if vp.size() > 4:
			continue  # the guards close-up is measured by the test itself
		_aim(Vector3(vp[1], 1.6, vp[2]), vp[3], 0.0, false)
		for i in 30:
			await process_frame
		var gpu: Array[float] = []
		for i in FRAMES:
			await process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		gpu.sort()  # the median: other programs on the computer make single frames slow
		print("%-32s | %5d | %8d | %6.2f" % [vp[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), gpu[FRAMES / 2]])
