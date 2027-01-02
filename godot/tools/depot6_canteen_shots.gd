# The inside of the works canteen of depot 6 (#1280): pictures and frame cost. Needs a window, so always through quiet.py:
#   python godot/tools/quiet.py --resolution 1280x720 --fixed-fps 60 -s res://tools/depot6_canteen_shots.gd -- shots=<folder>/<prefix> [only=corner,palm] [bright=0.9] [torch=0]
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_canteen_shots.gd      (cost from the two PERF views, torch on)
# Without `shots` it prints draw calls, triangles and frame time; frames=N and measure=N set how long it waits and measures.
extends SceneTree

# name -> [eye position, yaw, pitch]; yaw 0 looks to z-, 180 to z+, -90 to x+
const VIEWS := {
	"corner": [Vector3(22.3, 1.7, 55.2), 60.0, -9.0],
	"palm": [Vector3(19.9, 1.6, 53.2), 50.0, -18.0],
	"panel": [Vector3(19.3, 1.5, 53.6), 52.0, -12.0],
	"table": [Vector3(20.9, 1.6, 53.5), 130.0, -28.0],
	"curtain": [Vector3(19.5, 1.7, 56.3), 88.0, 8.0],
	"hall": [Vector3(21.5, 1.7, 65.5), 8.0, -6.0],
	"sala": [Vector3(24.6, 1.7, 53.6), 158.0, -9.0],
	"laid": [Vector3(20.5, 1.5, 58.0), 142.0, -30.0],
	"hatch": [Vector3(20.3, 1.7, 65.0), 172.0, -2.0],
	"east": [Vector3(18.7, 1.7, 60.9), -50.0, -10.0],
	"kitchen": [Vector3(24.0, 1.7, 70.5), 106.0, -12.0],
	"stove": [Vector3(20.0, 1.7, 69.0), 200.0, -14.0],
	"pantry": [Vector3(22.9, 1.7, 68.4), -118.0, -14.0],
	"baths": [Vector3(24.5, 1.7, 75.9), 50.0, -12.0],
	"changing": [Vector3(20.3, 1.7, 77.0), -145.0, -12.0],
	"bench": [Vector3(22.1, 1.7, 78.9), 52.0, -16.0],
	"green": [Vector3(17.2, 1.7, 81.3), -52.0, -4.0],
	"yard": [Vector3(10.0, 1.7, 57.0), -90.0, 0.0],
}
const PERF := ["hall", "yard"]
const LENS := Vector3(0.12, -0.165, 0.0)  # where the hand holds the torch, from the eye

var _scene: Node3D
var _torch: SpotLight3D

func _initialize() -> void:
	_run()

func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.substr(name.length() + 1)
	return fallback

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	var player := _scene.get_node("Player")
	player.set_process_input(false)
	player.set_physics_process(false)
	var settle := int(_arg("frames", "8"))
	RenderingServer.render_loop_enabled = _arg("shots", "") == ""  # pictures: nothing is drawn while the place loads (needs --fixed-fps 60)
	for i in settle:
		await process_frame
	player.set_process(false)  # the hand would move the torch after every jump of the camera
	_torch = player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	_torch.position = LENS
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var bright := float(_arg("bright", "0"))
	if bright > 0.0:
		for e: WorldEnvironment in _scene.find_children("*", "WorldEnvironment", true, false):
			e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.environment.ambient_light_color = Color.WHITE
			e.environment.ambient_light_energy = bright
	var out := _arg("shots", "")
	var only := _arg("only", "").split(",", false)
	if out == "":
		await _perf(settle, int(_arg("measure", "20")))
	else:
		for id: String in VIEWS:
			if only.is_empty() or id in only:
				_aim(VIEWS[id])
				RenderingServer.render_loop_enabled = false  # nothing to see while it settles; needs --fixed-fps 60
				for i in settle * 4:
					await process_frame
				RenderingServer.render_loop_enabled = true
				for i in 5:
					await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 CANTEEN SHOTS OK")
	quit(0)

func _aim(v: Array) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	_torch.visible = _arg("torch", "1") != "0"
	_scene.call("update_cells")

func _perf(settle: int, frames: int) -> void:
	for id: String in PERF:
		_aim(VIEWS[id])
		for i in settle:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await process_frame
		print("%-10s | %d draws | %d tris | %.1f ms" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t0) / 1000.0 / frames])
