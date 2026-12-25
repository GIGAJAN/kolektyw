# Pictures of the station bar sample (#1123) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/bar_shots.gd -- out=<absolute folder> [only=notebook,letter] [bright]
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"hall_from_spawn": [Vector3(-2.55, 1.7, 5.6), -43.0, -7.0, false],
	"hall_from_counter": [Vector3(3.3, 1.7, 1.95), 128.0, -10.0, false],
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
	"front_window": [Vector3(1.15, 1.7, 3.0), 180.0, -8.0, false],
	"front_window_torch": [Vector3(1.15, 1.7, 3.0), 180.0, -8.0, true],
	"neon_street": [Vector3(1.15, 1.62, 9.6), 0.0, 0.0, false],
	"neon_1m": [Vector3(2.55, 1.75, 5.25), 180.0, 8.0, false],
	"radiator_1m": [Vector3(2.75, 1.45, 5.45), 176.0, -42.0, true],
	"window_side": [Vector3(-1.6, 1.7, 5.7), -115.0, -5.0, false],
	"ceiling": [Vector3(-2.55, 1.7, 5.6), -43.0, 28.0, false],
	"floor": [Vector3(-2.55, 1.7, 5.3), -35.0, -45.0, true],
	"back_wall_long": [Vector3(-1.0, 1.7, 5.3), 12.0, -4.0, true],
}
const BRIGHT := 7.0

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var bright := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		bright = bright or a == "bright"
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var place := (load("res://scenes/places/bar_sample.tscn") as PackedScene).instantiate() as Node3D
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
	for v: String in VIEWS:
		if not only.is_empty() and not only.has(v):
			continue
		var s := VIEWS[v] as Array
		player.position = (s[0] as Vector3) - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		_street(place, (s[0] as Vector3).z > 6.5)
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, v, "_brightened" if bright else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0)

# From the street the painted night is in the way, and the sample has no outside wall: four black boards stand in for it, only in this picture.
func _street(place: Node3D, on: bool) -> void:
	(place.get_node("Look/Night") as Node3D).visible = not on
	if not on or place.has_node("Boards"):
		return
	var boards := Node3D.new()
	boards.name = "Boards"
	place.add_child(boards)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = (load("res://scripts/palette.gd") as GDScript).get_script_constant_map()["NEAR_BLACK"]
	for b: Array in [[-5.3, 1.0, 8.0, 9.0], [7.6, 1.0, 8.0, 9.0], [1.15, -2.05, 12.0, 5.5], [1.15, 5.17, 12.0, 5.5]]:
		var q := QuadMesh.new()
		q.size = Vector2(b[2], b[3])
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = Vector3(b[0], b[1], 6.71)
		boards.add_child(mi)
