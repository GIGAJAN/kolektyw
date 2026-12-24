# The torch and the hand that holds it, from four sides on a neutral background, in full resolution (#837). Needs a window (not --headless).
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/torch_model_shot.gd -- <folder>
extends SceneTree

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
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
	cam.size = 0.42
	world.add_child(cam)
	cam.make_current()
	# as you see it, from the fingertips, from below (thumb and switch), from the lens
	var turns := [Vector3(35, 15, 0), Vector3(0, 100, 0), Vector3(-70, 0, 0), Vector3(10, 200, 0)]
	for i in 4:
		var arms: Node3D = (load("res://scripts/fp_arms.gd") as GDScript).new()
		var turn := Node3D.new()
		world.add_child(turn)
		turn.add_child(arms)
		turn.position = Vector3(-0.19 + 0.38 * (i % 2), 0.10 if i < 2 else -0.10, 0)
		turn.rotation_degrees = turns[i]
		arms.position = -(arms.get("FIST") as Vector3)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/torch_hand_turn.png")
	print("SHOT torch_hand_turn")
	quit()
