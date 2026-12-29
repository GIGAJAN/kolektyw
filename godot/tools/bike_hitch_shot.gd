# Pictures of the bike's home-made hitch on the allotments at night (#1184), lit by a torch held at the camera
# (the place's own night light is left as it is):
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_hitch_shot.gd -- <folder, full path> [fold=35] [torch=2.5]
# Writes <folder>/bike_hitch_bracket.png (the parked bike alone, the bracket close up), bike_hitch_side.png (the cart
# hitched, straight, from the side), bike_hitch_rear.png (from behind, the drawbar folded `fold` degrees), and from the
# saddle with the player's own eyes: bike_hitch_saddle.png (looking back over the shoulder, 110 degrees, at the hitch)
# and bike_hitch_ahead.png (straight ahead: nothing of the hitch may show). Prompts and hands are off in all of them.
# Needs a window (not --headless). The person's save is not written.
extends SceneTree

const PARK := Vector3(1.8, 0.02, 19.2)    # on the main path, far enough from the fence for a cart behind the bike

var _cam: Camera3D
var _torch: SpotLight3D

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _arg(key: String, other: String) -> String:
	for s in OS.get_cmdline_user_args():
		if s.begins_with(key + "="):
			return s.substr(key.length() + 1)
	return other

func _fail(why: String) -> void:
	print("SHOT FAIL: ", why)
	quit(1)

# `from` and `at` in the bike model's own space (+X forward, y up, +Z its chain side).
func _shot(model: Node3D, from: Vector3, at: Vector3, fov: float, path: String) -> void:
	_cam.fov = fov
	_cam.global_position = model.global_transform * from
	_cam.look_at(model.global_transform * at)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):   # prompts, notes and hands off; the retro pass stays
		var script := layer.get_script() as Script
		layer.visible = script != null and script.resource_path.ends_with("retro_pass.gd")
	await _frames(4)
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
	gs.state["cart_repaired"] = true
	await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(20)
	var bike := scene.get_node("BikeRide")
	if not bike.call("mount", player):
		return _fail("could not get on")
	player.global_position = PARK
	player.rotation.y = 0.0
	await _frames(5)
	if not bike.call("dismount"):
		return _fail("could not get off on the path")
	var model := bike.get("look") as Node3D
	var cart := scene.get_tree().get_first_node_in_group("scrap_cart") as CharacterBody3D
	if cart == null:
		return _fail("no cart at home")
	player.global_position = cart.call("handle_spot")
	player.call("show_arms", false)   # no hands in these pictures, walking or riding
	_cam = Camera3D.new()
	_cam.near = 0.03
	scene.add_child(_cam)
	_cam.make_current()
	_torch = SpotLight3D.new()
	_torch.light_energy = float(_arg("torch", "2.5"))
	_torch.spot_range = 7.0
	_torch.spot_angle = 30.0
	_cam.add_child(_torch)
	await _shot(model, Vector3(-1.42, 0.80, 0.62), Vector3(-0.74, 0.47, 0.0), 40.0, folder + "/bike_hitch_bracket.png")
	if not cart.call("grab", player):
		return _fail("could not take the cart: %s" % cart.get("last_note"))
	if not bike.call("hitch", cart, player):
		return _fail("could not hitch on the path: %s" % bike.get("last_note"))
	player.global_position = model.global_transform * Vector3(4.0, 0.02, -1.5)   # out of the picture
	await _shot(model, Vector3(-0.98, 0.74, 1.05), Vector3(-0.98, 0.62, 0.0), 50.0, folder + "/bike_hitch_side.png")
	var tow := bike.get("tow") as RefCounted
	var bar := (bike.call("ahead") as Vector3).rotated(Vector3.UP, deg_to_rad(float(_arg("fold", "35"))))
	var pose: Array = tow.call("_pose", tow.call("hitch_point"), bar)
	cart.global_position = pose[0]
	cart.rotation.y = pose[1]
	await _shot(model, Vector3(-1.70, 1.30, -1.15), Vector3(-0.95, 0.62, 0.05), 42.0, folder + "/bike_hitch_rear.png")
	# From the saddle, with the player's own camera; the torch moves to it.
	if not bike.call("mount", player):
		return _fail("could not get on")
	var riding_hands := model.get_node_or_null("BikeHands") as Node3D   # the hands on the bar are off too: this is about the hitch
	if riding_hands != null:
		riding_hands.visible = false
	var eyes := player.get_node("Head/Camera3D") as Camera3D
	_torch.reparent(eyes, false)
	eyes.make_current()
	for view: Array in [[-110.0, -66.0, "saddle"], [0.0, 0.0, "ahead"]]:
		bike.set("head_yaw", deg_to_rad(float(view[0])))
		bike.set("pitch", deg_to_rad(float(view[1])))
		await _frames(40)   # the view sinks into the saddle
		for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
			var script := layer.get_script() as Script
			layer.visible = script != null and script.resource_path.ends_with("retro_pass.gd")
		await _frames(3)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/bike_hitch_%s.png" % [folder, view[2]])
		print("SHOT %s/bike_hitch_%s.png" % [folder, view[2]])
	quit(0)
