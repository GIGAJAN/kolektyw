# The guard and his dog catching the player in the beam, for the front page of the repo (#749); needs a real window, NOT --headless:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/readme_guard_shot.gd -- <out.png>
# Nothing is posed: guard A walks his own route in depot 6 at 22:00, the player is put on his way and he reacts by himself.
extends SceneTree

const NIGHT := 1320.0
const AHEAD := 1.9      # metres in front of the guard
const ASIDE := 0.3     # radians off his line, so he is not dead centre

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("GameState").state["minutes"] = NIGHT
	await process_frame
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)  # the real mouse must not turn the camera
	player.set_physics_process(false)
	for i in 72:  # the walkable mesh is baked first, then the guards appear
		await process_frame
	var guard := scene.find_child("GuardA", true, false) as Node3D
	var ahead: Vector3 = (-guard.global_basis.z).rotated(Vector3.UP, ASIDE) * AHEAD
	player.global_position = guard.global_position + ahead
	player.look_at(guard.global_position)
	(player.get_node("Head") as Node3D).rotation.x = -0.05
	player.reset_physics_interpolation()
	scene.call("update_cells")
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("SHOT saved ", OS.get_cmdline_user_args()[0])
	quit(0)
