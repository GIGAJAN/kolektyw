# Pictures that show the wheels and the cranks turning (#1178, scripts/wheel_spin.gd): the bike with the cart on the
# hook, ridden at walking pace on the allotments at night.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/wheels_shot.gd -- <folder, full path>
# Writes <folder>/wheels_a.png and wheels_b.png (from behind and beside, the same standing camera, 0.1 s apart: compare the
# spokes, the pedals and the cart's spokes; a white lamp at the camera for these two only, prompts and hands off) and
# wheels_stand_up.png (the ridden bike from its left, close: the kickstand folded up, the same lamp) and
# wheels_saddle.png (from the saddle, looking down past the bar at the front wheel, as in the game).
# Needs a window. The person's save is not written.
extends SceneTree

const PARK := Vector3(1.8, 0.02, 19.2)    # on the main path, far enough from the fence for a cart behind the bike
const PACE := 1.4                         # m/s

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int, bike: Node = null) -> void:
	for i in n:
		if bike != null:
			bike.set("speed", PACE)
		await process_frame

func _save(path: String, bike: Node) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	var spins: Dictionary = (bike.get("look") as Node3D).get_node("Look/Front").get("spins")
	print("SHOT %s: %.2f m/s, rear wheel %.1f deg, cranks %.1f deg" % [path, bike.get("speed"), rad_to_deg(fposmod(float(spins["rear"].get("angle")), TAU)),
			rad_to_deg(fposmod(float(spins["cranks"].get("angle")), TAU))])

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
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	player.global_position = PARK
	player.rotation.y = 0.0
	await _frames(5)
	bike.call("dismount")
	var cart := scene.get_tree().get_first_node_in_group("scrap_cart") as CharacterBody3D
	player.global_position = cart.call("handle_spot")
	if cart == null or not cart.call("grab", player) or not bike.call("hitch", cart, player) or not bike.call("mount", player):
		print("SHOT FAIL: could not hitch the cart and get on: %s" % bike.get("last_note"))
		quit(1)
		return
	bike.set("head_yaw", 0.0)
	bike.set("pitch", deg_to_rad(-38.0))
	Input.action_press("move_forward")
	await _frames(300, bike)   # the note with the keys has gone
	await _save(folder + "/wheels_saddle.png", bike)
	var model := bike.get("look") as Node3D
	var cam := Camera3D.new()
	cam.fov = 46.0
	scene.add_child(cam)
	cam.global_position = model.global_transform * Vector3(-2.3, 0.75, -1.7)   # on the path behind it, to its left: the verges are tall grass
	cam.look_at(model.global_transform * Vector3(-0.5, 0.4, 0.0))
	cam.make_current()
	var lamp := OmniLight3D.new()
	lamp.omni_range = 7.0
	lamp.light_energy = 1.6
	cam.add_child(lamp)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):   # prompts and hands off; the retro pass stays
		var script := layer.get_script() as Script
		layer.visible = script != null and script.resource_path.ends_with("retro_pass.gd")
	await _frames(18, bike)
	await _save(folder + "/wheels_a.png", bike)
	await _frames(5, bike)   # with the frame the picture waits for: 0.1 s
	await _save(folder + "/wheels_b.png", bike)
	# the left side, close: the kickstand folded up under the chainstay, the crank going past it
	cam.fov = 72.0
	cam.global_position = model.global_transform * Vector3(-0.42, 0.40, -0.78)
	cam.look_at(model.global_transform * Vector3(-0.22, 0.27, 0.0))
	await _frames(3, bike)
	cam.global_position = model.global_transform * Vector3(-0.42, 0.40, -0.78)
	cam.look_at(model.global_transform * Vector3(-0.22, 0.27, 0.0))
	await _frames(1, bike)
	await _save(folder + "/wheels_stand_up.png", bike)
	quit(0)
