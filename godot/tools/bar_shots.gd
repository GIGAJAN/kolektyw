# Pictures of the station bar (#1123) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/bar_shots.gd -- out=<absolute folder> [only=notebook,letter] [bright] [outside]
# outside = the second sample (the house from outside), views OUTSIDE.
# depot = the bar where it stands in depot 6: views DEPOT, in the depot's own coordinates.
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"hall_from_spawn": [Vector3(-2.55, 1.7, 5.6), -43.0, -7.0, false],
	"hall_from_counter": [Vector3(3.3, 1.7, 1.95), 134.0, -2.0, false],
	"table_1m": [Vector3(-1.15, 1.62, 5.25), -2.0, -46.0, true],
	"table_news_1m": [Vector3(1.85, 1.62, 5.65), 0.0, -44.0, true],
	"west_side": [Vector3(-2.35, 1.7, 4.45), 101.0, -8.0, true],
	"west_corner": [Vector3(-1.9, 1.7, 3.0), 50.0, -14.0, true],
	"door": [Vector3(-2.2, 1.7, 3.9), 168.0, -14.0, false],
	"door_torch": [Vector3(-2.4, 1.6, 4.6), 175.0, -16.0, true],
	"fridge": [Vector3(-0.9, 1.7, 2.5), -28.0, -14.0, true],
	"counter": [Vector3(2.0, 1.7, 3.3), 0.0, -9.0, false],
	"counter_top_1m": [Vector3(1.45, 1.70, 1.95), -4.0, -45.0, false],
	"telephone_wall": [Vector3(2.85, 1.7, 2.42), -90.0, -7.0, false],
	"telephone_1m": [Vector3(3.05, 1.7, 2.45), -90.0, -12.0, true],
	"notebook": [Vector3(2.30, 1.62, 1.75), 0.0, -48.0, false],
	"letter": [Vector3(1.22, 1.62, 1.72), 0.0, -50.0, false],
	"drawing": [Vector3(1.0, 1.5, 0.75), 0.0, -14.0, true],
	"behind": [Vector3(3.55, 1.7, 0.45), 100.0, -30.0, true],
	"front_window": [Vector3(1.15, 1.7, 2.3), 180.0, 4.0, false],
	"front_window_torch": [Vector3(1.15, 1.7, 2.3), 180.0, 4.0, true],
	"neon_1m": [Vector3(2.55, 1.75, 5.25), 180.0, 8.0, false],
	"radiator_1m": [Vector3(2.75, 1.45, 5.45), 176.0, -42.0, true],
	"window_side": [Vector3(-1.6, 1.7, 5.7), -115.0, -5.0, false],
	"ceiling": [Vector3(-2.55, 1.7, 5.6), -43.0, 28.0, false],
	"floor": [Vector3(-2.55, 1.7, 5.3), -35.0, -45.0, true],
	"back_wall_long": [Vector3(-1.0, 1.7, 5.3), 12.0, -4.0, true],
}
const OUTSIDE := {
	"outside_front": [Vector3(3.2, 1.7, 13.4), 17.0, 4.0, false],
	"outside_door": [Vector3(-1.1, 1.7, 10.6), 18.0, -1.0, false],
	"outside_side": [Vector3(9.6, 1.7, 7.6), 65.0, 5.0, false],
	"outside_west": [Vector3(-10.4, 1.7, 7.2), -62.0, 4.0, false],
	"outside_back": [Vector3(3.6, 4.4, -4.4), 150.0, -30.0, true],
	"outside_back_low": [Vector3(1.8, 1.7, -4.6), 160.0, 2.0, true],
	"outside_open_door": [Vector3(-1.9, 1.7, 2.7), 172.0, -4.0, false, true],
	"barrel_1m": [Vector3(3.2, 1.7, -2.6), 199.0, -18.0, true],
	"wall_1m": [Vector3(-4.0, 1.7, 8.2), 14.0, 4.0, true],
	"bench_1m": [Vector3(0.9, 1.6, 8.7), 8.0, -32.0, true],
	"board_1m": [Vector3(-1.6, 1.6, 8.0), 4.0, -2.0, false],
	"canopy_under": [Vector3(-2.2, 1.7, 8.6), 14.0, 24.0, true],
	"roof_top": [Vector3(-0.5, 8.5, -3.2), 180.0, -52.0, true],
	"yard_1m": [Vector3(-0.3, 1.6, -2.3), 178.0, -30.0, true],
	"east_wall": [Vector3(8.2, 1.7, 3.2), 90.0, 2.0, true],
	"ground": [Vector3(0.0, 13.0, 9.0), 0.0, -80.0, false],
}
const DEPOT := {
	"depot_road": [Vector3(-13.5, 1.7, -29.5), 153.0, 5.0, false],
	"depot_road_far": [Vector3(8.0, 1.7, -25.5), 75.0, 2.0, false],
	"depot_door": [Vector3(-16.2, 1.7, -24.3), 170.0, 2.0, false],
	"depot_open_door": [Vector3(-16.65, 1.7, -22.6), 180.0, -4.0, false, true],
	"depot_from_door": [Vector3(-16.65, 1.7, -18.8), 137.0, -7.0, false, true],
	"depot_from_counter": [Vector3(-22.5, 1.7, -15.15), -46.0, -2.0, false],
	"depot_gap": [Vector3(-13.1, 1.7, -21.8), 180.0, -3.0, true],
	"depot_west_wall": [Vector3(-28.5, 1.7, -18.0), -80.0, 2.0, false],
	"depot_platform": [Vector3(-26.0, 2.5, -4.0), -28.0, -8.0, false],
	"depot_back": [Vector3(-24.5, 1.7, -9.0), -60.0, 0.0, true],
	"depot_foot": [Vector3(-19.0, 1.6, -22.4), 175.0, -35.0, true],
}
const BRIGHT := 7.0

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var bright := false
	var depot := OS.get_cmdline_user_args().has("depot")
	var outside := depot or OS.get_cmdline_user_args().has("outside")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		bright = bright or a == "bright"
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var place := (load("res://scenes/places/%s.tscn" % ("depot6" if depot else "bar_outside_sample" if outside else "bar_sample")) as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	RenderingServer.render_loop_enabled = false  # nothing to see yet: saves minutes on a computer without a graphics card
	for i in 40:
		await process_frame
	RenderingServer.render_loop_enabled = true
	var bar := place.get("bar") as Node3D if depot else place
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	if bright:
		var env := (place.get_node("WorldEnvironment") as WorldEnvironment).environment
		env.ambient_light_energy = BRIGHT
		env.fog_enabled = false
	paused = true  # the player's hands would drag the torch behind when the camera jumps
	var head := player.get_node("Head") as Node3D
	var torch := player.get_node("Head/Camera3D/Flashlight") as Node3D
	var views := DEPOT if depot else OUTSIDE if outside else VIEWS
	for v: String in views:
		if not only.is_empty() and not only.has(v):
			continue
		var s := views[v] as Array
		player.position = (s[0] as Vector3) - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		if outside:
			bar.call("_process", 0.0)  # paused: the air of the room does not follow by itself
			(bar.get("door") as SwingDoor).set_want(1 if s.size() > 4 else 0, true, true)
		if depot:
			place.call("update_cells")
		for i in 4 if depot else 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, v, "_brightened" if bright else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0)
