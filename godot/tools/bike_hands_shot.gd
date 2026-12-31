# Pictures of the hands on the bar and the torch strapped to it (#1181, scripts/bike_hands.gd), on the allotments at
# night, the torch on, the HUD as in the game:
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_hands_shot.gd -- <folder, full path> [straight]
# Writes <folder>/bike_hands_walk_ref.png (on foot at the same spot: the walking torch hand, to compare with),
# bike_hands_straight.png (riding, the mouse left level: the gaze rests BIKE.restPitchDeg lower by itself, as in all of
# these), bike_hands_glance.png (the mouse 10 degrees down), bike_hands_down.png (the view 45 degrees down), bike_hands_side_left.png
# and bike_hands_side_right.png (the head turned 80 degrees each way, the mouse 25 down), bike_hands_lookback.png (a crouch key held), bike_hands_turn.png (in a leaning left turn), bike_hands_lock_left.png and
# bike_hands_lock_right.png (walking pace, the bar hard over, the default view). With `straight` only the first two.
# Also prints how bright the skin of the hand is in the first two (mean luminance 0-255 of the pixels where a hand is
# drawn and not cloth: the picture is taken again with the skin painted flat, then black: where the two differ is skin).
# Needs a window. The person's save is not written.
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it
const CLOTH_V := 290.0 / 512.0            # on arms_grimy.png the skin lies above this line (fp_sleeve.gd CLOTH)

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _picture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _save(path: String) -> Image:
	var image: Image = await _picture()
	if image.save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
	else:
		print("SHOT %s" % path)
	return image

# The mean luminance of the skin in `image`, which was drawn just now with the meshes `on`.
func _skin_light(what: String, image: Image, on: Array) -> void:
	var paint := Shader.new()   # test colours, never seen in the game
	paint.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled;\nuniform float lit;\nvoid fragment() { ALBEDO = vec3(UV.y < %f ? lit : 0.0); }" % CLOTH_V
	var flat := ShaderMaterial.new()
	flat.shader = paint
	var was := []
	for m: MeshInstance3D in on:
		was.append(m.material_override)
		m.material_override = flat
	paused = true
	flat.set_shader_parameter("lit", 1.0)
	await _frames(3)
	var white: Image = await _picture()
	flat.set_shader_parameter("lit", 0.0)
	await _frames(3)
	var black: Image = await _picture()
	for i in on.size():
		(on[i] as MeshInstance3D).material_override = was[i]
	paused = false
	var sum := 0.0
	var n := 0
	for y in image.get_height():
		for x in image.get_width():
			if white.get_pixel(x, y).g - black.get_pixel(x, y).g > 0.25:
				var c := image.get_pixel(x, y)
				sum += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0
				n += 1
	print("SKIN %s: mean luminance %.1f of 255 over %d pixels" % [what, sum / maxi(n, 1), n])

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var brief := OS.get_cmdline_user_args().has("straight")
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
	var image: Image = await _save(folder + "/bike_hands_straight.png")
	var hands := (bike.get("look") as Node3D).get_node("BikeHands")
	var riding_at := player.global_position
	await _skin_light("riding straight", image, [hands.get_node("Arms/Skin")])
	if not brief:
		await _rest_of_the_ride(folder, bike)
	Input.action_release("move_forward")
	bike.set("speed", 0.0)
	await _frames(20)
	bike.call("dismount")
	await _frames(10)
	player.global_position = riding_at
	player.rotation.y = 0.0
	(player.get_node("Head") as Node3D).rotation.x = 0.0
	(bike.get("look") as Node3D).visible = false   # it would stand in the picture, its bar where the hand is
	await _frames(90)
	image = await _save(folder + "/bike_hands_walk_ref.png")
	var walking: Node = player.get("_hands")
	await _skin_light("on foot", image, [walking.call("_skin")])
	quit(0)

func _rest_of_the_ride(folder: String, bike: Node) -> void:
	bike.set("pitch", deg_to_rad(-10.0))   # a glance at the bar: how most people ride
	await _frames(4)
	await _save(folder + "/bike_hands_glance.png")
	bike.set("pitch", deg_to_rad(-36.0))
	await _frames(4)
	await _save(folder + "/bike_hands_down.png")
	bike.set("pitch", deg_to_rad(-25.0))
	for side: String in ["left", "right"]:
		bike.set("head_yaw", deg_to_rad(80.0 if side == "left" else -80.0))
		await _frames(4)
		await _save("%s/bike_hands_side_%s.png" % [folder, side])
	bike.set("pitch", 0.0)
	bike.set("head_yaw", 0.0)
	Input.action_press("crouch_hold")
	await _frames(90)
	await _save(folder + "/bike_hands_lookback.png")
	Input.action_release("crouch_hold")
	await _frames(90)
	bike.set("pitch", 0.0)
	bike.set("head_yaw", 0.0)
	Input.action_press("move_left")
	await _frames(80)
	await _save(folder + "/bike_hands_turn.png")
	print("SHOT lean %.1f deg" % rad_to_deg(float(bike.get("lean"))))
	Input.action_release("move_left")
	Input.action_release("move_forward")
	for lock: String in ["left", "right"]:
		Input.action_press("move_" + lock)
		for i in 150:
			bike.set("speed", 1.2)
			await process_frame
		print("SHOT bar %.1f deg" % rad_to_deg(float(bike.get("steer"))))
		await _save("%s/bike_hands_lock_%s.png" % [folder, lock])
		Input.action_release("move_" + lock)
