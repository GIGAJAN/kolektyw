# The pattern shop on the top floor of the depot 6 warehouse (#1278): pictures and frame cost. Needs a window, so always through quiet.py:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_store_shots.gd -- shots=<folder>/<prefix> [only=people,rack] [modes=light,torch,dark] [bright=0.9]
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_store_shots.gd      (cost from the two PERF views, torch on)
# light = raised ambient, torch = the night with the torch, dark = the night without it. Without `shots` it prints draw calls, triangles and frame time; frames=N and measure=N set how long it waits and measures.
extends SceneTree

# name -> [eye position, yaw, pitch]; yaw 0 looks to z-, 180 to z+, -90 to x+
const VIEWS := {
	"people": [Vector3(-89.6, 10.25, 119.0), 0.0, -4.0],
	"close": [Vector3(-90.75, 10.25, 114.3), 6.0, -6.0],
	"bench": [Vector3(-90.4, 10.25, 117.4), -35.0, -22.0],
	"rack": [Vector3(-92.6, 10.25, 116.6), 62.0, -12.0],
	"stairs": [Vector3(-92.2, 10.25, 125.0), -8.0, -3.0],
	"gear": [Vector3(-92.3, 10.25, 112.4), 32.0, -18.0],
	"hall": [Vector3(-79.2, 2.9, 113.5), 103.0, -6.0],
	"floor1": [Vector3(-79.3, 6.6, 110.4), 132.0, -10.0],
}
const PERF := ["people", "stairs", "hall", "floor1"]
const LENS := Vector3(0.12, -0.165, 0.0)  # where the hand holds the torch, from the eye

var _scene: Node3D
var _torch: SpotLight3D
var _torch_on := true
var _ambient := {}  # Environment -> [source, colour, energy] of the game's own night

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
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var out := _arg("shots", "")
	if out == "":
		await _perf(settle, int(_arg("measure", "20")))
	else:
		for mode: String in _arg("modes", "light,torch,dark").split(",", false):
			_light(float(_arg("bright", "0.9")) if mode == "light" else 0.0)
			_torch_on = mode != "dark"
			var only := _arg("only", "").split(",", false)
			for id: String in VIEWS:
				if only.is_empty() or id in only:
					_aim(VIEWS[id])
					for i in settle:
						await process_frame
					root.get_texture().get_image().save_png("%s_%s_%s.png" % [out, id, mode])
	print("DEPOT6 STORE SHOTS OK")
	quit(0)

# Raised ambient light to judge shapes and paint by; 0 = the night as it is in the game.
func _light(bright: float) -> void:
	for w: WorldEnvironment in _scene.find_children("*", "WorldEnvironment", true, false):
		var e := w.environment
		if not _ambient.has(e):
			_ambient[e] = [e.ambient_light_source, e.ambient_light_color, e.ambient_light_energy]
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if bright > 0.0 else _ambient[e][0]
		e.ambient_light_color = Color.WHITE if bright > 0.0 else _ambient[e][1]
		e.ambient_light_energy = bright if bright > 0.0 else _ambient[e][2]

func _aim(v: Array) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	_torch.visible = _torch_on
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
