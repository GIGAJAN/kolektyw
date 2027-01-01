# Pictures of the folding bike's dynamo lamp (#1182, scripts/bike_lamp.gd) on the allotments at night, from the saddle,
# the HUD as in the game:
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_lamp_shot.gd -- <folder, full path>
# Writes <folder>/bike_lamp_rest.png (standing, torch off), bike_lamp_slow.png (held at 2 m/s, torch off),
# bike_lamp_fast.png (cruising, torch off), bike_lamp_both.png (cruising, torch on) and bike_lamp_model.png (the parked
# bike's dynamo and lamp close up from outside: a white lamp at the camera for this picture only, and the lamp made
# to glow as at full speed so that its glass can be judged). Needs a window. The person's save is not written.
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _save(path: String, bike: Node) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
		return
	var lamp := (bike.get("look") as Node3D).get_node("Look/Lamp")
	print("SHOT %s: %.2f m/s, lamp energy %.3f" % [path, bike.get("speed"), float(lamp.call("energy"))])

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
	var torch := player.get_node("Head/Camera3D/Flashlight") as Light3D
	torch.visible = false
	var bike := scene.get_node("BikeRide")
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	player.global_position = START
	player.rotation.y = 0.0
	bike.set("head_yaw", 0.0)
	bike.set("pitch", deg_to_rad(-8.0))
	await _frames(280)   # the note with the keys has gone
	await _save(folder + "/bike_lamp_rest.png", bike)
	for i in 100:
		bike.set("speed", 2.0)
		await process_frame
	await _save(folder + "/bike_lamp_slow.png", bike)
	Input.action_press("move_forward")
	await _frames(170)
	await _save(folder + "/bike_lamp_fast.png", bike)
	torch.visible = true
	await _frames(6)
	await _save(folder + "/bike_lamp_both.png", bike)
	Input.action_release("move_forward")
	torch.visible = false
	bike.set("speed", 0.0)
	await _frames(20)
	if not bike.call("dismount"):
		print("SHOT FAIL: could not get off")
	await _frames(5)
	var model := (bike.get("look") as Node3D).get_node("Look") as Node3D
	var lamp := model.get_node("Lamp")
	lamp.set_physics_process(false)
	for i in 20:
		lamp.call("tick", 1.0 / 60.0, 4.5, true)
	if lamp.get("light") != null:
		(lamp.get("light") as Light3D).visible = false   # only the glass: the beam would wash the picture out
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.03
	scene.add_child(cam)
	var front: Transform3D = model.global_transform * (lamp as Node3D).transform
	cam.global_position = front * Vector3(0.56, 0.50, 0.62)
	cam.look_at(front * Vector3(0.385, 0.57, 0.02))
	cam.make_current()
	var extra := OmniLight3D.new()
	extra.omni_range = 4.0
	extra.light_energy = 1.3
	cam.add_child(extra)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):   # prompts and hands off; the retro pass stays
		var script := layer.get_script() as Script
		layer.visible = script != null and script.resource_path.ends_with("retro_pass.gd")
	await _frames(4)
	await _save(folder + "/bike_lamp_model.png", bike)
	quit(0)
