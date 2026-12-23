# Screenshots of the external torch hand (#837, look sample) and today's one from the same frame. Needs a window (not --headless).
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/fp_hand_xr_shot.gd -- <folder> <old|xr> <place> <name> [at=x,y,z,yaw,pitch] [dark] [retro=off]
#   ... -- <folder> turn      the posed fist with its torch and sleeve from four sides on a neutral background
# `dark`: the torch gives no light but the hand stays up. In a place it also prints what the hands' own view draws.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HandXr := preload("res://scripts/fp_hand_xr.gd")
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")
const Arms := preload("res://scripts/fp_arms.gd")
var _a: PackedStringArray

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_a = OS.get_cmdline_user_args()
	if _a[1] == "turn":
		_turn()
	else:
		_place()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_a[0], what])
	print("SHOT ", what)

func _place() -> void:
	GameData.load_data("player")["HANDS"]["rightModel"] = _a[1]
	root.get_node("GameState").state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", not "retro=off" in _a)
	var scene := (load("res://scenes/places/%s.tscn" % _a[2]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)   # the real mouse must not turn the camera
	for arg in _a:
		if arg.begins_with("at="):
			var n := arg.substr(3).split_floats(",")
			player.position = Vector3(n[0], n[1], n[2])
			player.rotation.y = deg_to_rad(n[3])
			(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])
	if "dark" in _a:
		(player.get("_flashlight") as Light3D).light_energy = 0.0
		(player.get("_hands").get("_spill") as Light3D).visible = false
		(player.get("_hands").get("_torch") as Node3D).call("light", false)
	await _frames(60)
	await _snap("%s_%s" % [_a[3], _a[1]])
	var view: SubViewport = player.get("_hands_view")
	print("SHOT %s hands draw %d calls, %d triangles" % [_a[1], view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	quit()

func _turn() -> void:
	Engine.set_meta("retro_on", false)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Palette.FELT_GREY
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Palette.ALUMINIUM_LIGHT
	env.environment.ambient_light_energy = 0.45
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 2)
	cam.size = 0.40
	world.add_child(cam)
	cam.make_current()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = load(Arms.TEXTURE) as Texture2D
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	# about as you see it, from the fingertips' side, from below (the thumb), from above (the back)
	var views := [Basis(Vector3.RIGHT, deg_to_rad(30)) * Basis(Vector3.UP, deg_to_rad(20)), Basis(Vector3.UP, deg_to_rad(80)), Basis(Vector3.RIGHT, deg_to_rad(-90)), Basis(Vector3.RIGHT, deg_to_rad(90))]
	for i in 4:
		var h := Node3D.new()
		world.add_child(h)
		var torch := (load("res://scenes/torch.tscn") as PackedScene).instantiate() as Node3D
		h.add_child(torch)
		var hand := HandXr.new()
		h.add_child(hand)
		hand.build(cloth)
		hand.transform = HandXr.place(Vector3(0, 0, TorchMesh.GRIP_Z), Vector3.FORWARD)
		h.transform = Transform3D(views[i], Vector3([-0.22, 0.06, -0.20, 0.13][i], [0.09, 0.10, -0.09, -0.10][i], 0))
	await _frames(4)
	await _snap("turn")
	quit()
