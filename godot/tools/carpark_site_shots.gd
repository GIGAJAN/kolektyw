# Pictures of the whole night car park (#861) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/carpark_site_shots.gd -- out=<absolute folder> [only=row_1,garages] [bright]
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened). The dying lamp is held off,
# or on for the views that say so.
extends SceneTree

# name -> eye position, yaw, pitch, torch on, dying lamp on
const VIEWS := {
	"from_vehicle": [Vector3(7.6, 1.7, 14.2), 12.0, 0.0, false, false],
	"row_1": [Vector3(-1.6, 1.7, -1.6), -74.0, -3.0, false, false],
	"row_1_back": [Vector3(35.4, 1.7, -1.9), 74.0, -3.0, false, true],
	"row_2": [Vector3(-1.2, 1.7, -17.2), -78.0, -4.0, false, false],
	"row_2_back": [Vector3(39.5, 1.7, -17.4), 78.0, -4.0, false, true],
	"row_3": [Vector3(-2.6, 1.7, -25.6), -104.0, -4.0, false, false],
	"dark_half": [Vector3(24.0, 1.7, -19.5), -98.0, 0.0, true, false],
	"dark_half_lamp": [Vector3(24.0, 1.7, -19.5), -98.0, 0.0, false, true],
	"workable_side": [Vector3(6.6, 1.7, -16.2), 28.0, -14.0, false, false],
	"workable_low": [Vector3(5.6, 0.45, -11.9), 84.0, -4.0, true, false],
	"garages": [Vector3(43.0, 1.7, -14.6), -92.0, 0.0, true, false],
	"garage_junk": [Vector3(48.4, 1.7, -10.6), -99.0, -8.0, true, false],
	"burnt": [Vector3(16.8, 1.7, -16.9), 47.0, -10.0, true, false],
	"bonnet_up": [Vector3(17.6, 1.7, -0.6), -20.0, -10.0, true, false],
	"skip_kiosk": [Vector3(31.2, 1.7, -27.0), -56.0, 0.0, true, true],
	"heavy_gate": [Vector3(5.3, 1.6, 9.0), -30.0, 0.0, false, false],
	"heavy_east": [Vector3(48.5, 1.6, -20.0), 78.0, 0.0, false, true],
	"heavy_row_3": [Vector3(-8.0, 1.6, -32.0), 210.0, 0.0, false, false],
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
	var place := (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 40:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var env := (place.get_node("WorldEnvironment") as WorldEnvironment).environment
	if bright:
		env.ambient_light_energy = BRIGHT
		env.fog_enabled = false
	paused = true  # the player's hands would drag the torch behind when the camera jumps
	var head := player.get_node("Head") as Node3D
	var torch := player.get_node("Head/Camera3D/Flashlight") as Node3D
	var tail := "_brightened" if bright else ""
	for v: String in VIEWS:
		if not only.is_empty() and not only.has(v):
			continue
		var s := VIEWS[v] as Array
		player.position = (s[0] as Vector3) - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		place.get_node("LampDying/Flicker").call("_set_lit", s[4])
		await _shot("%s/%s%s.png" % [out, v, tail])
	if only.is_empty() or only.has("overview"):  # the layout from above: always lit, no pixels
		env.ambient_light_energy = BRIGHT
		env.fog_enabled = false
		place.get_node("RetroPass").set("visible", false)
		root.scaling_3d_scale = 1.0
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 54.0
		cam.far = 200.0
		cam.position = Vector3(19.9, 80, -11.5)
		cam.rotation_degrees.x = -90
		place.add_child(cam)
		cam.make_current()
		await _shot("%s/overview%s.png" % [out, tail])
	quit(0)

func _shot(path: String) -> void:
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("SHOT %s draw_calls=%d primitives=%d" % [path.get_file(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
