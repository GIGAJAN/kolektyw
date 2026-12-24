# Wagon hall (#698), loco hall and workshops (#648) of depot 6 from the inside: pictures and frame cost of its photo surfaces (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_hall_shots.gd -- shots=<folder>/<prefix> [only=<view,view>]
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_hall_shots.gd          (cost: two rounds per view, torch on)
# Pictures: <prefix>_<view>.png with the picture settings of the game and the hand torch on; views in DARK also as <view>_dark.
# bright=X lifts the ambient light, only for hunting repeats and seams. On a computer without a graphics card: size=960x540 frames=8 (pictures
# smaller, fewer frames before each).
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"gate": [Vector3(-35.2, 1.7, 49.0), 90.0, -9.0],
	"track": [Vector3(-52.0, 1.7, 46.9), 107.0, -10.0],
	"floor": [Vector3(-60.0, 1.7, 47.2), 70.0, -28.0],
	"pit": [Vector3(-55.0, 1.7, 46.7), 168.0, -37.0],
	"wall_4m": [Vector3(-58.6, 1.7, 48.2), 186.0, 6.0],
	"wall_1m5": [Vector3(-59.4, 1.7, 50.6), 180.0, -4.0],
	"wall_west": [Vector3(-81.5, 1.7, 41.8), 93.0, 12.0],
	"column": [Vector3(-63.2, 1.7, 48.6), 160.0, 10.0],
	"roof": [Vector3(-41.0, 1.7, 49.0), 100.0, 42.0],
	"wall_long": [Vector3(-83.0, 1.7, 34.2), -66.0, 6.0],
	"lok_track": [Vector3(-40.0, 1.7, 64.0), 90.0, -5.0],
	"lok_wall_3m": [Vector3(-70.0, 1.7, 60.3), 0.0, 6.0],
	"lok_pit": [Vector3(-60.0, 1.7, 65.2), 200.0, -35.0],
	"war_wide": [Vector3(-46.0, 1.7, 80.0), 60.0, 0.0],
	"war_columns": [Vector3(-60.0, 1.7, 80.0), 25.0, 10.0],
	"war_back": [Vector3(-60.0, 1.7, 82.0), 180.0, 6.0],
	"machines": [Vector3(-46.0, 1.7, 80.0), 90.0, -2.0],
	"lathe": [Vector3(-65.7, 1.65, 81.1), 4.0, -14.0],
	"lathe_1m": [Vector3(-66.3, 1.6, 79.2), 8.0, -28.0],
	"press": [Vector3(-58.9, 1.65, 81.0), -20.0, -3.0],
	"press_side": [Vector3(-55.0, 1.65, 80.3), 41.0, 2.0],
	"press_1m": [Vector3(-57.95, 1.65, 79.2), -8.0, -14.0],
	"full_west": [Vector3(-46.0, 1.7, 80.6), 90.0, -4.0],
	"full_east": [Vector3(-80.0, 1.7, 80.6), -90.0, -4.0],
	"north_row": [Vector3(-66.4, 1.7, 79.6), 180.0, -9.0],
	"east_end": [Vector3(-62.6, 1.7, 80.6), -90.0, -6.0],
	"big_press": [Vector3(-57.5, 1.7, 78.3), 197.0, 8.0],
	"big_press_balcony": [Vector3(-54.4, 5.3, 87.4), 26.0, -20.0],
	"stack": [Vector3(-55.2, 1.65, 79.3), 6.0, -36.0],
	"drill": [Vector3(-78.4, 1.65, 80.6), 204.0, -7.0],
	"drill_1m": [Vector3(-77.85, 1.65, 82.15), 206.0, -3.0],
	"wheel_shop": [Vector3(-75.6, 1.7, 80.6), 90.0, -8.0],
	"wheel_lathe": [Vector3(-81.6, 1.7, 80.4), 8.0, -20.0],
	"wheel_lathe_1m": [Vector3(-81.0, 0.2, 78.0), 27.0, -6.0],
	"wheel_pit": [Vector3(-87.0, 1.7, 77.9), -98.0, -22.0],
	"wheel_press": [Vector3(-84.0, 1.65, 80.9), 168.0, -8.0],
	"wheel_press_1m": [Vector3(-84.4, 1.65, 82.7), 188.0, -14.0],
	"wheelsets": [Vector3(-78.6, 1.65, 80.6), 142.0, -20.0],
	"wheel_gallery": [Vector3(-76.5, 5.6, 75.6), 108.0, -46.0],
	"wheel_tray": [Vector3(-82.7, 0.2, 78.4), -48.0, -26.0],  # standing in the pit, at the swarf
	"strip_0": [Vector3(-57.2, 1.7, 89.3), -135.0, -4.0],
	"strip_door": [Vector3(-63.5, 1.7, 92.6), 0.0, -3.0],
	"strip_1": [Vector3(-82.8, 5.2, 89.2), 130.0, -4.0],
	"strip_2": [Vector3(-75.8, 8.7, 89.2), 118.0, -2.0],
}
const DARK := ["gate", "track"]
const PERF := ["gate", "track", "wall_long", "lok_track", "war_wide", "strip_0", "strip_2"]
const LENS := Vector3(0.12, -0.165, 0.0)  # where the hand holds the torch, from the eye
const FRAMES := 200

var _scene: Node3D
var _torch: SpotLight3D

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)  # with a title bar 1080 lines do not fit on a full HD screen
	var size := Vector2i(1920, 1080)
	var settle := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("size="):
			size = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.substr(5).get_slice("x", 1)))
		elif a.begins_with("frames="):
			settle = int(a.substr(7))
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(Vector2i.ZERO)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	var player := _scene.get_node("Player")
	player.set_process_input(false)
	player.set_physics_process(false)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in settle:
		await process_frame
	# The hand moves the torch light every frame, and after a jump of the camera it can be metres off: hold it still. After _ready, which
	# would switch the processing on again.
	player.set_process(false)
	_torch = player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	_torch.position = LENS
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
		elif a.begins_with("bright="):
			for e: WorldEnvironment in _scene.find_children("*", "WorldEnvironment", true, false):
				e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				e.environment.ambient_light_color = Color.WHITE
				e.environment.ambient_light_energy = float(a.substr(7))
	if out == "":
		await _perf()
	else:
		for id: String in VIEWS:
			for torch: bool in ([true, false] if id in DARK else [true]):
				var name := id + ("" if torch else "_dark")
				if only.is_empty() or name in only:
					_aim(VIEWS[id], torch)
					for i in settle:
						await process_frame
					root.get_texture().get_image().save_png("%s_%s.png" % [out, name])
	print("DEPOT6 HALL SHOTS OK")
	quit(0)

func _aim(v: Array, torch: bool) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	_torch.visible = torch
	_scene.call("update_cells")

func _perf() -> void:
	print("%-11s | %5s | %8s | %8s | %6s" % ["view", "draws", "tris", "frame ms", "gpu ms"])
	for turn in 2:
		for id: String in PERF:
			_aim(VIEWS[id], true)
			for i in 40:
				await process_frame
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for i in FRAMES:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			print("%-11s | %5d | %8d | %8.2f | %6.2f" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES, gpu / FRAMES])
