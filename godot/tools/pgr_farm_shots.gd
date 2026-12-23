# Pictures of the farm's real buildings (#856) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/pgr_farm_shots.gd -- out=<absolute folder> [only=a_passage,shop_pit] [bright] [dark]
# dark = the torch off (file name ends in _dark). bright = more ambient light and no fog, to judge shapes and surfaces (file name ends in _brightened).
extends SceneTree

# name -> eye (x, height, n on the farm's plan), yaw (0 = north, 90 = west), pitch, torch on
const VIEWS := {
	"a_outside_west": [Vector3(33.5, 1.75, 41.0), -68.0, 2.0, true],
	"a_outside_along": [Vector3(47.0, 1.75, 43.4), -62.0, 0.0, true],
	"a_outside_lane": [Vector3(60.0, 1.75, 62.5), 118.0, 0.0, true],
	"a_gable_west": [Vector3(29.0, 1.75, 51.0), -86.0, 2.0, true],
	"a_gable_east": [Vector3(85.5, 1.75, 50.6), 78.0, 0.0, true],
	"a_passage": [Vector3(36.6, 1.85, 52.0), -90.0, 0.0, true],
	"a_passage_mid": [Vector3(55.0, 1.85, 52.3), -80.0, 6.0, true],
	"a_stalls": [Vector3(48.0, 1.85, 47.4), -58.0, -8.0, true],
	"a_collapse": [Vector3(63.0, 1.85, 52.4), -58.0, 4.0, true],
	"a_feed_room": [Vector3(38.9, 1.85, 50.2), 160.0, -12.0, true],
	"b_lane": [Vector3(62.0, 1.75, 61.5), -36.0, 0.0, true],
	"b_inside": [Vector3(49.0, 1.85, 72.2), -86.0, 4.0, true],
	"b_open_end": [Vector3(76.5, 1.85, 72.0), 78.0, 4.0, true],
	"shop_yard": [Vector3(14.5, 1.75, 40.5), 8.0, 4.0, true],
	"shop_east": [Vector3(24.0, 1.75, 50.5), 60.0, 4.0, true],
	"shop_door": [Vector3(12.0, 1.85, 47.0), -8.0, -4.0, true],
	"shop_bench": [Vector3(12.0, 1.85, 53.2), 72.0, -10.0, true],
	"shop_back": [Vector3(11.6, 1.85, 57.0), -35.0, -6.0, true],
	"shop_window": [Vector3(11.0, 1.85, 53.6), -58.0, -4.0, false],
	"shop_pit_above": [Vector3(12.1, 1.9, 58.4), 196.0, -34.0, true],
	"shop_pit_inside": [Vector3(13.0, 0.42, 51.0), 2.0, 8.0, true],
}
# The depot 6 halls taken the very same way: how dark an inside may be (#856). `place=depot6` on the command line.
const DEPOT := {
	"depot_wagon_hall_west": [Vector3(-37.0, 1.7, -42.0), 90.0, 0.0, true],
	"depot_wagon_hall_north": [Vector3(-37.0, 1.7, -42.0), 0.0, 0.0, true],
	"depot_wagon_hall_south": [Vector3(-60.0, 1.7, -42.0), 180.0, 0.0, true],
	"depot_wagon_hall_back": [Vector3(-60.0, 1.7, -42.0), -90.0, 0.0, true],
	"depot_loco_hall_west": [Vector3(-37.0, 1.7, -62.0), 90.0, 0.0, true],
	"depot_foundry": [Vector3(-38.0, 1.7, -111.0), 0.0, 0.0, true],
}
const BRIGHT := 5.0

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var bright := false
	var dark := false
	var scene := "pgr"
	var views := VIEWS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		bright = bright or a == "bright"
		dark = dark or a == "dark"
		if a == "place=depot6":
			scene = "depot6"
			views = DEPOT
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var place := (load("res://scenes/places/%s.tscn" % scene) as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 40:
		await process_frame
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
	for v: String in views:
		if not only.is_empty() and not only.has(v):
			continue
		var s := views[v] as Array
		var eye: Vector3 = s[0]
		player.position = Vector3(eye.x, eye.y - 1.7, -eye.z)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3] and not dark
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, v, "_brightened" if bright else "_dark" if dark else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0)
