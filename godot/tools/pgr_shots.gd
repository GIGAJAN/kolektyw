# Pictures of the farm sample (#854) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/pgr_shots.gd -- out=<absolute folder> [only=wide,gate] [bright]
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"wall_10m_lamp": [Vector3(2.3, 1.7, 10.0), 15.0, 1.0, false],
	"wall_torch": [Vector3(-2.35, 1.7, 2.5), 2.0, 1.0, true],
	"gate_torch": [Vector3(1.6, 1.8, 4.1), -28.0, -4.0, true],
	"ground_trough_torch": [Vector3(-2.3, 1.75, 5.2), 32.0, -24.0, true],
	"wide_forest": [Vector3(8.8, 1.7, 10.6), 41.0, 6.0, false],
	"road_low": [Vector3(6.6, 1.7, 7.4), 62.0, -12.0, false],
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
	var place := (load("res://scenes/places/pgr_sample.tscn") as PackedScene).instantiate() as Node3D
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
		player.position = s[0] - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, v, "_brightened" if bright else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0)
