# Screenshots of your own hands in one place with the arms healthy, hurt and bad (#773), all from the same spot in one run:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/fp_hand_shot.gd -- <folder> <place> [retro=off] [at=x,y,z,yaw,pitch]
# Needs a window (not --headless).
extends SceneTree

const ARMS := {"healthy": 40.0, "hurt": 24.0, "bad": 8.0}

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", not "retro=off" in a)
	var scene := (load("res://scenes/places/%s.tscn" % a[1]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()   # nobody walks up to you in the middle of the pictures
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)   # the real mouse must not turn the camera
	for arg in a:
		if arg.begins_with("at="):
			var n := arg.substr(3).split_floats(",")
			player.position = Vector3(n[0], n[1], n[2])
			player.rotation.y = deg_to_rad(n[3])
			(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])
	for look: String in ARMS:
		gs.state["health"]["arms"] = ARMS[look]
		for i in 60:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [a[0], a[1], look])
		print("SHOT %s %s draw_calls=%d primitives=%d" % [a[1], look, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
