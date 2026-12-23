# Screenshots of the free hand with the sausage (#324) in one place: held, drawn back, mid-swing, after; all from the same spot:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/throw_hand_shot.gd -- <folder> <place> [retro=off] [at=x,y,z,yaw,pitch]
# Needs a window (not --headless).
extends SceneTree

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
	for i in 60:
		await process_frame
	var hand: Node3D = player.find_children("ThrowHand", "", true, false)[0]
	var throwing: Throwing = hand.get("_throwing")
	throwing.set_process(false)   # the key is not really down: the shots drive it by hand
	hand.set_process(false)
	gs.bag_add("sausage")
	await _shot(a, "0_before")
	throwing.begin("sausage")
	hand.step(1.0)
	await _shot(a, "1_held")
	throwing.charge = 5.0
	hand.step(1.0)
	await _shot(a, "2_drawn")
	throwing.release()
	hand.step(0.075)
	await _shot(a, "3_swing")
	hand.step(1.0)
	hand.step(1.0)
	await _shot(a, "4_after")
	quit()

func _shot(a: PackedStringArray, what: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[1], what])
	print("SHOT %s %s draw_calls=%d primitives=%d" % [a[1], what, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
