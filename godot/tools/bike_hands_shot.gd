# Pictures of the hands on the bar and the torch strapped to it (#1181, scripts/bike_hands.gd), from the saddle on the
# allotments at night, the torch on, the HUD as in the game:
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_hands_shot.gd -- <folder, full path>
# Writes <folder>/bike_hands_straight.png (riding, the default view), bike_hands_down.png (looking 45 degrees down),
# bike_hands_side.png (the head turned 90 degrees left), bike_hands_turn.png (in a leaning left turn),
# bike_hands_lock_left.png (walking pace, the bar hard left, the default view), bike_hands_lock_right.png (hard right,
# looking 30 degrees down), bike_hands_back_left.png and bike_hands_back_right.png (standing, the head turned 110
# degrees and 35 down: your own shoulder), bike_hands_lookback.png (the look over the shoulder, a crouch key held)
# and bike_hands_outside.png (a camera beside the bike, with a lamp of its own). Needs a window. The person's save is not written.
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
		return
	print("SHOT %s" % path)

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.save_path = "user://shot_save.json"
	gs.state["minutes"] = 1320.0   # 22:00
	await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(30)
	(player.get_node("Head/Camera3D/Flashlight") as Light3D).visible = true
	var bike := scene.get_node("BikeRide")
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	player.global_position = START
	player.rotation.y = 0.0
	bike.set("head_yaw", 0.0)
	bike.set("pitch", 0.0)
	await _frames(280)   # the note with the keys has gone
	Input.action_press("move_forward")
	await _frames(170)
	await _save(folder + "/bike_hands_straight.png")
	bike.set("pitch", deg_to_rad(-45.0))
	await _frames(4)
	await _save(folder + "/bike_hands_down.png")
	bike.set("pitch", deg_to_rad(-20.0))
	bike.set("head_yaw", deg_to_rad(90.0))
	await _frames(4)
	await _save(folder + "/bike_hands_side.png")
	bike.set("pitch", 0.0)
	bike.set("head_yaw", 0.0)
	Input.action_press("move_left")
	await _frames(80)
	await _save(folder + "/bike_hands_turn.png")
	print("SHOT lean %.1f deg" % rad_to_deg(float(bike.get("lean"))))
	Input.action_release("move_left")
	Input.action_release("move_forward")
	for lock: Array in [["move_left", 0.0, "left"], ["move_right", -30.0, "right"]]:
		Input.action_press(lock[0])
		bike.set("pitch", deg_to_rad(float(lock[1])))
		for i in 150:
			bike.set("speed", 1.2)
			await process_frame
		print("SHOT bar %.1f deg" % rad_to_deg(float(bike.get("steer"))))
		await _save("%s/bike_hands_lock_%s.png" % [folder, lock[2]])
		Input.action_release(lock[0])
	bike.set("speed", 0.0)
	await _frames(60)
	for back: Array in [[110.0, "left"], [-110.0, "right"]]:
		bike.set("head_yaw", deg_to_rad(float(back[0])))
		bike.set("pitch", deg_to_rad(-35.0))
		await _frames(6)
		await _save("%s/bike_hands_back_%s.png" % [folder, back[1]])
	bike.set("head_yaw", 0.0)
	bike.set("pitch", 0.0)
	Input.action_press("crouch_hold")
	await _frames(90)
	await _save(folder + "/bike_hands_lookback.png")
	Input.action_release("crouch_hold")
	await _frames(60)
	var cam := Camera3D.new()
	cam.fov = 50.0
	player.add_child(cam)
	cam.position = Vector3(1.3, 1.45, -1.3)
	cam.look_at(player.global_position + player.global_basis * Vector3(0.0, 1.05, -0.55))
	cam.make_current()
	var lamp := OmniLight3D.new()   # for this one picture only: without it the night hides what is to be judged
	lamp.omni_range = 5.0
	lamp.light_energy = 1.2
	cam.add_child(lamp)
	await _frames(4)
	await _save(folder + "/bike_hands_outside.png")
	quit(0)
