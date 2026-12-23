# Screenshots and numbers of the torch hand (#837) at one spot: healthy, hurt (with the rag) and with the sausage in the other hand.
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/torch_hand_shot.gd -- <folder> <place> <name> [retro=off] [at=x,y,z,yaw,pitch]
# Prints per picture: the share of the screen height from the top of the torch hand to the bottom edge, brightness (0..255, mean of the
# finished picture) of the hand and of what the middle of the beam lights, distance eye to fist, how far the beam starts from the lens,
# and what the hands' own view draws. `lamps` as the name lists the lamps of the place instead. Needs a window (not --headless).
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
	if a[2] == "lamps":
		for l: Node3D in scene.find_children("*", "Light3D", true, false):
			print("LAMP ", l.get_path(), " ", l.global_position.snappedf(0.1), " visible ", l.is_visible_in_tree(), " energy ", (l as Light3D).light_energy)
		quit()
		return
	print("AT ", player.global_position, " yaw ", rad_to_deg(player.rotation.y))
	await _shot(a, player, "healthy")
	gs.state["health"]["arms"] = 24.0
	for i in 60:
		await process_frame
	await _shot(a, player, "hurt")
	gs.state["health"]["arms"] = 40.0
	for i in 60:
		await process_frame
	var hand: Node3D = player.find_children("ThrowHand", "", true, false)[0]
	var throwing: Throwing = hand.get("_throwing")
	throwing.set_process(false)   # the key is not really down: driven by hand
	hand.set_process(false)
	gs.bag_add("sausage")
	throwing.begin("sausage")
	hand.step(1.0)
	await _shot(a, player, "throw")
	quit()

func _shot(a: PackedStringArray, player: Node3D, what: String) -> void:
	for i in 3:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [a[0], a[2], what])
	var view: SubViewport = player.get("_hands_view")
	var mask := view.get_texture().get_image()
	var top := img.get_height()
	var hand := 0.0
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(img.get_width() / 2, img.get_width(), 2):   # the right half: the torch hand
			if mask.get_pixel(x, y).a > 0.5:
				top = mini(top, y)
				hand += img.get_pixel(x, y).get_luminance()
				n += 1
	var lit := 0.0
	for y in 40:
		for x in 40:
			lit += img.get_pixel(img.get_width() / 2 - 80 + x * 4, img.get_height() / 2 - 80 + y * 4).get_luminance() / 1600.0
	var arms: Node3D = player.get("_hands")
	var cam: Camera3D = player.get("_camera")
	var skel: Skeleton3D = arms.get("_skel")
	var fist := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("f_middle.01.R")).origin
	var lens := cam.to_local(arms.call("lens_position"))
	var beam: Vector3 = (player.get("_flashlight") as Node3D).position
	print("SHOT %s %s: hand %.1f%% of the height, brightness %.1f, middle of the beam %.1f, fist %.3f m from the eye, fov %.1f, lens %s, beam off by %.4f m, hands: %d draw calls %d triangles" % [a[2], what,
		100.0 * (img.get_height() - top) / img.get_height(), 255.0 * hand / maxi(n, 1), 255.0 * lit, fist.distance_to(cam.global_position),
		(player.get("_hands_cam") as Camera3D).fov, lens.snappedf(0.001), Vector2(lens.x - beam.x, lens.y - beam.y).length(),
		view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
