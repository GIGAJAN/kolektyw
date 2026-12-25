# What lies beyond the fence of depot 6 (#746): the same cameras before and after, with the cost of each view (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_surroundings_shot.gd -- out=<folder>/<prefix> [only=a_fence,...] [hide] [nopoplars] [bright[=30]] [void]
# nopoplars = without the planted row (#1098). hide = the surroundings are switched off: the "before" picture and numbers of the same build. bright = fog off and much light, to look
# for seams and repeats the night hides. void = the sky is painted pink and every pink pixel under the horizon is counted: a hole in the
# world. Prints draw calls and triangles per camera (Godot's own monitors).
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
	"north_fence": [Vector3(-14.0, 1.7, 155.5), 180.0, 0.0, false],
	"north_fence_torch": [Vector3(-14.0, 1.7, 155.5), 180.0, 0.0, true],
	"west_fence": [Vector3(-99.2, 1.7, 88.0), 90.0, 0.0, false],
	"west_fence_torch": [Vector3(-99.2, 1.7, 88.0), 90.0, 0.0, true],
	"south_fence": [Vector3(-52.0, 1.7, -39.2), 0.0, 0.0, false],
	"south_fence_torch": [Vector3(-52.0, 1.7, -39.2), 0.0, 0.0, true],
	"corner_ne": [Vector3(98.5, 1.7, 154.8), -135.0, 0.0, false],
	"corner_nw": [Vector3(-99.0, 1.7, 155.5), 135.0, 0.0, false],
	"corner_sw": [Vector3(-98.5, 1.7, -38.8), 45.0, 0.0, false],
	"corner_se": [Vector3(98.5, 1.7, -39.0), -45.0, 0.0, false],
	"west_track": [Vector3(-88.0, 1.7, 1.9), 90.0, -2.0, false],
	"west_path_torch": [Vector3(-98.6, 1.7, 60.0), 90.0, -8.0, true],
	"north_road": [Vector3(-60.0, 1.7, 153.5), 180.0, -2.0, false],
	"north_road_outer": [Vector3(31.5, 1.7, 150.0), 180.0, -2.0, false],
	"south_road_w": [Vector3(-22.5, 1.7, -33.0), 0.0, -2.0, false],
	"south_road_e_torch": [Vector3(22.5, 1.7, -33.0), 0.0, -4.0, true],
	"high_tanks_north": [Vector3(6.0, 11.7, 144.0), 170.0, -3.0, false],
	"high_roof_west": [Vector3(-60.0, 11.7, 96.6), 100.0, -3.0, false],
	"high_roof_north": [Vector3(-60.0, 11.7, 96.6), 200.0, -3.0, false],
	"high_gallery_south": [Vector3(2.0, 8.7, 75.0), 8.0, -3.0, false],
	"yard_north": [Vector3(4.0, 1.7, 107.0), 178.0, 6.0, false],
	"station_south": [Vector3(-2.0, 2.8, -3.0), 40.0, 4.0, false],
	# the planted poplars (#1098): along each row, from the works, close with the torch
	"poplars_south": [Vector3(-99.0, 1.7, 7.6), -97.0, 8.0, false],
	"poplars_south_torch": [Vector3(-70.0, 1.7, 7.4), -120.0, 4.0, true],
	"poplars_station": [Vector3(-30.0, 1.7, -8.5), 118.0, 6.0, false],
	"poplars_road": [Vector3(31.5, 1.7, 36.0), -172.0, 8.0, false],
	"poplars_road_south": [Vector3(31.5, 1.7, 100.0), -8.0, 8.0, false],
	"poplars_yard": [Vector3(14.0, 1.7, 56.0), -100.0, 8.0, false],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var hide := false
	var bright := false
	var light := 3.0
	var bare := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		hide = hide or a == "hide"
		bright = bright or a.begins_with("bright")
		if a.begins_with("bright="):
			light = float(a.substr(7))
		bare = bare or a == "void"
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
	if "nopoplars" in OS.get_cmdline_user_args():
		(map.get_node("Poplars") as Node3D).visible = false
	if bright:
		var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
		env.fog_enabled = false
		env.ambient_light_energy = light
	if bare:
		var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.MAGENTA
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		for n in get_nodes_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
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
		var t0 := Time.get_ticks_usec()
		for f in 10:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 10000.0
		print("COST %-18s frame %7.1f ms  draws %5d  triangles %8d" % [id, ms, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if bare:
			_void(id, head.get_node("Camera3D") as Camera3D)
		if out != "":
			root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 SURROUNDINGS SHOTS OK")
	quit(0)

# Pink pixels whose ray points below the horizon: there the world has no ground and no trees.
func _void(id: String, cam: Camera3D) -> void:
	var img := root.get_texture().get_image()
	var k := cam.get_viewport().get_visible_rect().size / Vector2(img.get_size())
	var under := 0
	var pink := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if cam.project_ray_normal(Vector2(x, y) * k).y < 0.0:
				under += 1
				var c := img.get_pixel(x, y)
				pink += int(c.r > 0.7 and c.b > 0.7 and c.g < 0.3)
	print("VOID %-18s %d of %d pixels under the horizon" % [id, pink, under])
