# Pictures of the traction wires of depot 6 (#767); needs a window, so run it through quiet.py:
#   python godot/tools/quiet.py --resolution 1920x1080 -s res://tools/depot6_catenary_shots.gd -- shots=<folder>/<prefix> [only=<view,view>] [light=X]
# Saves <prefix>_<view>.png and prints draw calls and triangles of every view. light=X: more ambient light, to look for repeats and gaps.
extends SceneTree

# name -> [eye position, yaw (0 looks -z, 90 looks -x), pitch, torch]
const VIEWS := {
	"a_track": [Vector3(40.0, 1.7, 1.2), 90.0, 9.0, false],
	"b_mast": [Vector3(-60.3, 1.7, -0.9), 38.0, 42.0, true],
	"b_portal": [Vector3(16.5, 1.7, 6.4), 60.0, 38.0, true],
	"c_wagon_roof": [Vector3(13.0, 6.2, 16.2), 28.0, 4.0, true],
	"c_loop_roof_height": [Vector3(-36.0, 6.2, 6.0), 70.0, 9.0, true],
	"d_shed_door": [Vector3(99.3, 1.7, -8.6), 48.0, 32.0, true],
	"bridge_side": [Vector3(45.0, 1.7, 7.2), 78.0, 14.0, false],
	"bridge_under": [Vector3(34.6, 1.7, 2.4), 90.0, 48.0, true],
	"bridge_deck": [Vector3(31.5, 8.85, 19.5), 0.0, -8.0, true],
	"bridge_foot": [Vector3(43.8, 1.7, 21.5), 68.0, 14.0, true],
	"bridge_platform": [Vector3(19.0, 2.4, -3.0), -115.0, 14.0, true],
	"bridge_path": [Vector3(42.3, 1.7, 26.5), 60.0, -12.0, true],
	"bridge_view": [Vector3(31.0, 8.85, 7.0), 110.0, -10.0, false],
	"plate": [Vector3(53.6, 1.7, -1.0), 0.0, 16.0, true],
	"plate_1m": [Vector3(53.8, 1.7, -1.75), 0.0, 24.0, true],
	"anchor": [Vector3(86.6, 1.7, 2.2), 138.0, 14.0, true],
	"foot": [Vector3(-60.6, 1.7, 4.3), 135.0, -20.0, true],
	"far": [Vector3(-10.0, 1.7, 2.6), 90.0, 8.0, false],
	"east_gate": [Vector3(31.5, 1.6, 33.0), 90.0, 0.0, false],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var prefix := ""
	var only: PackedStringArray = []
	var light := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			prefix = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("light="):
			light = float(a.substr(6))
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 60:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	paused = true  # people and flickering lamps stand still
	if light >= 0.0:
		for n in scene.find_children("*", "WorldEnvironment", true, false):
			(n as WorldEnvironment).environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			(n as WorldEnvironment).environment.ambient_light_energy = light
	var head := player.get_node("Head") as Node3D
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var at: Array = VIEWS[view]
		player.position = (at[0] as Vector3) - Vector3(0, head.position.y, 0)
		player.rotation.y = deg_to_rad(at[1])
		head.rotation.x = deg_to_rad(at[2])
		(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = at[3]
		scene.call("update_cells")
		for i in 20:
			await process_frame
		print("VIEW %-20s draw_calls=%d triangles=%d" % [view, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if prefix != "":
			root.get_texture().get_image().save_png("%s_%s.png" % [prefix, view])
	quit(0)
