# What lies beyond the fence of depot 6 (#746): the same cameras before and after, with the cost of each view (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_surroundings_shot.gd -- out=<folder>/<prefix> [only=a_fence,...] [hide] [bright]
# hide = the surroundings are switched off: the "before" picture and numbers of the same build. bright = fog off and much light, to look
# for seams and repeats the night hides. Prints draw calls and triangles per camera (Godot's own monitors).
extends SceneTree

# name -> [eye position, yaw, pitch, torch]
const VIEWS := {
	"a_fence": [Vector3(98.2, 1.7, 40.0), -90.0, 0.0, false],
	"b_fence_torch": [Vector3(98.2, 1.7, 40.0), -90.0, 0.0, true],
	"c_roof": [Vector3(94.0, 8.7, 38.0), -90.0, -4.0, false],
	"d_tracks": [Vector3(90.0, 1.7, 4.8), -90.0, -2.0, false],
	"e_tanks": [Vector3(15.5, 11.7, 144.0), -72.0, -3.0, false],
	"h_gallery": [Vector3(2.0, 8.7, 77.0), -94.0, -3.0, false],  # the gallery over the coal heap
	"f_corner": [Vector3(99.0, 1.7, 62.0), -112.0, 0.0, false],
	"g_road_torch": [Vector3(94.0, 1.7, -34.5), -97.0, -4.0, true],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var hide := false
	var bright := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		hide = hide or a == "hide"
		bright = bright or a == "bright"
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	var player := map.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 60:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var ours := map.get_node_or_null("Surroundings") as Node3D
	if ours != null:
		ours.visible = not hide
	if bright:
		var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
		env.fog_enabled = false
		env.ambient_light_energy = 3.0
	paused = true  # people and flickering lamps stand still, so before and after differ only by the surroundings
	var head := player.get_node("Head") as Node3D
	for id: String in VIEWS:
		if not only.is_empty() and not id in only:
			continue
		var v: Array = VIEWS[id]
		player.global_position = v[0] - Vector3(0, 1.7, 0)
		player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
		head.position = Vector3(0, 1.7, 0)
		head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
		(head.get_node("Camera3D/Flashlight") as Node3D).visible = v[3]
		map.call("update_cells")
		for f in 20:
			await process_frame
		print("COST %-14s draws %5d  triangles %8d" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if out != "":
			root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 SURROUNDINGS SHOTS OK")
	quit(0)
