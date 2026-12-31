# Two pictures from the saddle on the allotments at night (#1178): riding straight up the main path, and in a leaning turn.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_ride_shot.gd -- <folder, full path> [pitch=deg] [head=deg] [key=move_left] [eye=m] [back=m] [outside=1]
# Writes <folder>/bike_ride_straight.png and bike_ride_turn.png. Needs a window (not --headless). The person's save is not written.
# pitch, head: where the head looks. eye, back: try another eyeHeight / seatBackM without touching data/bike.json.
# outside=1: seen by a camera riding along beside the bike, to check the model under the rider (wheels on the ground, the lean).
# cart=1 (#1179): the bike is ridden onto the main path and left there, the repaired scrap cart is hooked on with the real
#   calls and towed off in a left turn; one picture from outside, <folder>/bike_cart_turn.png.
#   [straight=N] ticks of W alone, then [frames=N] ticks of W + A (or key=move_right) before it (default 0 and 110),
#   [cam=x,y,z] metres from the hook (x east, z south). lookback=1: instead, the rider's own view over the shoulder
#   (a crouch key held), <folder>/bike_cart_lookback.png.
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it
const PARK := Vector3(1.8, 0.02, 19.2)    # the same path, far enough from the fence for a cart behind the bike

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

func _save(player: Node3D, bike: Node, path: String) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
		return
	print("SHOT %s: at %s, %.2f m/s, lean %.1f deg, view roll %.1f deg" % [path, player.global_position, bike.get("speed"),
			rad_to_deg(float(bike.get("lean"))), rad_to_deg((player.get_node("Head") as Node3D).rotation.z)])

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.save_path = "user://shot_save.json"
	gs.state["minutes"] = 1320.0   # 22:00
	gs.state["cart_repaired"] = _arg("cart", "") != ""
	await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(30)
	var bike := scene.get_node("BikeRide")
	if _arg("cart", "") != "":
		await _cart_turn(scene, player, bike, folder)
		quit(0)
		return
	for pair: Array in [["eye", "eyeHeight"], ["back", "seatBackM"]]:
		if _arg(pair[0], "") != "":
			(bike.get("cfg") as Dictionary)[pair[1]] = float(_arg(pair[0], ""))
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	player.global_position = START
	player.rotation.y = 0.0
	bike.set("head_yaw", deg_to_rad(float(_arg("head", "0"))))   # getting on keeps the way you looked: here, straight ahead
	bike.set("pitch", deg_to_rad(float(_arg("pitch", "0"))))
	if _arg("outside", "") != "":
		var cam := Camera3D.new()
		cam.fov = 40.0
		player.add_child(cam)
		cam.position = Vector3(-2.6, 1.0, -2.6)
		cam.look_at(player.global_position + Vector3(0.0, 0.6, -0.5))
		cam.make_current()
	await _frames(280)   # the note with the keys has gone
	Input.action_press("move_forward")
	await _frames(170)
	await _save(player, bike, folder + "/bike_ride_straight.png")
	Input.action_press(_arg("key", "move_left"))
	await _frames(80)
	await _save(player, bike, folder + "/bike_ride_turn.png")
	quit(0)

# The bike on the path, the cart from its place by the shed into the player's hands, then on the hook; a left turn.
func _cart_turn(scene: Node, player: CharacterBody3D, bike: Node, folder: String) -> void:
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		return
	player.global_position = PARK
	player.rotation.y = 0.0
	await _frames(5)
	if not bike.call("dismount"):
		print("SHOT FAIL: could not get off on the path")
		return
	var cart := scene.get_tree().get_first_node_in_group("scrap_cart") as CharacterBody3D
	if cart == null:
		print("SHOT FAIL: no cart at home")
		return
	player.global_position = cart.call("handle_spot")
	if not cart.call("grab", player):
		print("SHOT FAIL: could not take the cart at %s: %s" % [cart.global_position, cart.get("last_note")])
		return
	if not bike.call("hitch", cart, player):
		print("SHOT FAIL: could not hitch on the path: %s" % bike.get("last_note"))
		return
	var tow := bike.get("tow") as RefCounted
	print("SHOT hitched on the path: cart at %s, handle %.3f m from the hook, I stand at %s" % [cart.global_position,
			(cart.call("handle_spot") as Vector3).distance_to(tow.call("hitch_point")), player.global_position])
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		return
	bike.set("head_yaw", 0.0)
	await _frames(280)   # the note with the keys has gone
	Input.action_press("move_forward")
	await _frames(int(_arg("straight", "0")))
	Input.action_press(_arg("key", "move_left"))
	await _frames(int(_arg("frames", "110")))
	if _arg("lookback", "") != "":
		# From the saddle, a crouch key held: the look over the shoulder at the cart (#1185).
		Input.action_release(_arg("key", "move_left"))
		Input.action_press("crouch_hold")
		await _frames(50)
		print("SHOT looking back: head %.1f deg" % rad_to_deg(float(bike.call("looking_yaw"))))
		await _save(player, bike, folder + "/bike_cart_lookback.png")
		Input.action_release("crouch_hold")
		return
	var off := _arg("cam", "2.6,1.5,2.4").split_floats(",")
	var hook: Vector3 = tow.call("hitch_point")
	var cam := Camera3D.new()
	cam.fov = 45.0
	scene.add_child(cam)
	cam.global_position = hook + Vector3(off[0], off[1], off[2])
	cam.look_at(hook + Vector3.UP * 0.5)
	cam.make_current()
	print("SHOT towing: %.2f m/s, drawbar folded %.1f deg, %d ticks taken back, bike at %s, cart at %s" % [bike.get("speed"),
			rad_to_deg(float(tow.get("angle"))), tow.get("refused"), player.global_position, cart.global_position])
	await _save(player, bike, folder + "/bike_cart_turn.png")
