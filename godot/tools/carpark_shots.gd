# Pictures of the night car park sample (#860) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/carpark_shots.gd -- out=<absolute folder> [only=lot,booth] [bright]
# bright = the same picture with the ambient light at BRIGHT and no fog, to judge the surfaces (file name ends in _brightened).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"lot_from_gate": [Vector3(5.3, 1.7, 13.2), -9.0, 0.0, false],
	"lot_inside": [Vector3(6.2, 1.7, 7.4), 20.0, -1.0, false],
	"puddle": [Vector3(3.2, 1.7, 3.6), 2.0, -14.0, false],
	"lot_wide": [Vector3(13.6, 1.7, 3.6), 62.0, 1.0, false],
	"garages_lamp": [Vector3(-3.4, 1.7, -2.2), 78.0, 0.0, false],
	"garage_open_torch": [Vector3(-7.6, 1.7, -0.2), 124.0 - 74.0, -5.0, true],
	"estate_3m": [Vector3(2.75, 1.7, -4.6), -56.0, -10.0, false],
	"estate_crouch": [Vector3(3.0, 1.05, -6.5), -76.0, -16.0, true],
	"estate_low": [Vector3(4.0, 0.5, -6.6), -74.0, -4.0, true],
	"saloon_bricks": [Vector3(3.6, 1.7, -0.9), 38.0, -12.0, false],
	"saloon_canvas": [Vector3(8.7, 1.7, -0.9), -36.0, -10.0, true],
	"booth": [Vector3(6.4, 1.7, 9.2), -62.0, 0.0, false],
	"fence_blocks": [Vector3(-3.6, 1.7, 1.5), -8.0, 5.0, false],
	"ground_torch": [Vector3(4.8, 1.7, 6.6), 40.0, -32.0, true],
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
	var place := (load("res://scenes/places/carpark_sample.tscn") as PackedScene).instantiate() as Node3D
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
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, v, "_brightened" if bright else ""])
		print("SHOT %s draw_calls=%d primitives=%d" % [v, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit(0)
