# Inside the lorry garages and the dispatcher's house of depot 6 (#1279): pictures and frame cost. Needs a window, so always through quiet.py:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_garage_in_shots.gd -- shots=<folder>/<prefix> [only=station,lathe] [bright=0.9] [torch=0]
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_garage_in_shots.gd      (cost from the two PERF views, torch on)
# Without `shots` it prints draw calls, triangles and frame time; frames=N and measure=N set how long it waits and measures.
extends SceneTree

# name -> [eye position, yaw, pitch]; yaw 0 looks to z-, 180 to z+, -90 to x+
const VIEWS := {
	"gate2": [Vector3(13.4, 1.7, 100.9), -92.0, -2.0],
	"station": [Vector3(18.95, 1.7, 104.35), -30.0, -9.0],
	"cab": [Vector3(19.0, 1.75, 103.0), -8.0, -4.0],
	"rear": [Vector3(24.5, 1.7, 103.6), 14.0, -10.0],
	"hall": [Vector3(24.5, 1.7, 93.6), 165.0, -8.0],
	"gate4": [Vector3(13.4, 1.7, 110.2), -88.0, -2.0],
	"disp": [Vector3(24.5, 4.7, 114.9), 118.0, -14.0],
}
const PERF := ["gate2", "hall"]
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
	RenderingServer.render_loop_enabled = false  # without a GPU most of the time goes into frames nobody keeps
	for i in settle:
		await process_frame
	RenderingServer.render_loop_enabled = true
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
				RenderingServer.render_loop_enabled = false
				for i in settle:
					await process_frame
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 GARAGE INSIDE SHOTS OK")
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
		RenderingServer.render_loop_enabled = false
		for i in settle:
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await process_frame
		print("%-10s | %d draws | %d tris | %.1f ms" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), (Time.get_ticks_usec() - t0) / 1000.0 / frames])
