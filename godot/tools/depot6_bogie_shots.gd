# The inside of the bogie hall of depot 6 (#1277): pictures and frame cost. Needs a window, so always through quiet.py:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_bogie_shots.gd -- shots=<folder>/<prefix> [only=station,lathe] [bright=0.9] [torch=0]
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_bogie_shots.gd      (cost from the two PERF views or only=..., torch on)
# Without `shots` it prints draw calls, triangles and frame time; frames=N and measure=N set how long it waits and measures.
extends SceneTree

# name -> [eye position, yaw, pitch]; yaw 0 looks to z-, 180 to z+, -90 to x+
const VIEWS := {
	"station": [Vector3(0.5, 1.7, 47.0), -134.0, -9.0],
	"lathe": [Vector3(4.3, 1.7, 48.6), -128.0, -14.0],
	"lathe_end": [Vector3(3.9, 1.7, 46.9), -148.0, -14.0],
	"wheels": [Vector3(1.6, 1.6, 50.9), -128.0, -28.0],
	"back": [Vector3(4.5, 1.7, 52.6), 180.0, -14.0],
	"behind": [Vector3(7.6, 1.7, 46.6), 172.0, -14.0],
	"from_gate": [Vector3(-2.6, 1.7, 35.6), -155.0, 0.0],
	"hall": [Vector3(-2.4, 6.0, 26.75), -145.0, -31.0],
	"frame": [Vector3(0.2, 1.7, 43.6), -138.0, -16.0],
	"press": [Vector3(2.4, 1.7, 38.6), -125.0, -10.0],
	"changing": [Vector3(-0.5, 1.7, 57.0), 155.0, -18.0],
	"store": [Vector3(0.4, 1.7, 57.0), -155.0, -18.0],
	"ceiling": [Vector3(0.4, 1.7, 36.6), -160.0, 42.0],
	"ceiling_far": [Vector3(-1.6, 1.7, 29.0), -157.0, 27.0],
	"lamp": [Vector3(3.6, 1.7, 49.2), -120.0, 18.0],
}
const PERF := ["station", "from_gate"]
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
	for i in settle:
		await process_frame
	player.set_process(false)  # the hand would move the torch after every jump of the camera
	_torch = player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	_torch.position = LENS
	_hide_hud()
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
				for i in settle:
					await process_frame
				_hide_hud()  # a jump of the camera can bring up a message
				await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 BOGIE SHOTS OK")
	quit(0)

func _hide_hud() -> void:
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false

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
	var only := _arg("only", "").split(",", false)
	for id: String in (PERF if only.is_empty() else only):
		_aim(VIEWS[id])
		for i in settle:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await process_frame
		print("%-10s | %d draws | %d tris | %.1f ms" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t0) / 1000.0 / frames])
