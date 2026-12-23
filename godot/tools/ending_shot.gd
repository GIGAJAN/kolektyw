# Pictures of the finale (#867), needs a real window, NOT --headless:
#   python godot/tools/quiet.py --fixed-fps 30 -s res://tools/ending_shot.gd -- <folder> [second:name ...]
# Saves lever.png, then frames of the film at those seconds, then the elevator after it (by night and by day).
# Run it with a separate user folder: it saves the game.
extends SceneTree

var _dir: String

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	await process_frame
	root.get_node("Menu").queue_free()
	var places := root.get_node("Places")
	places.set("autostart", false)
	places.set("current", "plots")
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["elevator"]["stage"] = 6
	gs.state["minutes"] = 1380.0
	var place := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _wait(40)
	var site := place.get_node("ElevatorSite") as Node3D
	var p := place.get_node("Player") as CharacterBody3D
	var lever := site.get_node("Lever") as Node3D
	p.global_position = lever.to_global(Vector3(0.25, 0.05, 1.7))
	_look(p, lever.to_global(Vector3(0, 0.9, 0)))
	await _wait(40)
	_save("lever")
	_look(p, lever.to_global(Vector3(0, 1.05, 0.16)))
	await _wait(10)
	var film: Node3D = load("res://scripts/elevator_ending.gd").start(site)
	site.get_node("Lever").call("pull_down")
	var t := 0.0
	var want: Array = []
	for a: String in args.slice(1):
		want.append([float(a.get_slice(":", 0)), a.get_slice(":", 1)])
	while is_instance_valid(film):
		await process_frame
		t += 1.0 / 30.0
		if not want.is_empty() and t >= float(want[0][0]):
			await RenderingServer.frame_post_draw
			_save(String(want[0][1]))
			want.pop_front()
	for hour: Array in [[1380.0, "after_night"], [720.0, "after_day"]]:
		gs.state["minutes"] = hour[0]
		p.global_position = site.to_global(Vector3(-13.0, 0.05, 9.0))
		_look(p, site.to_global(Vector3(0, 10.5, 0)))
		await _wait(60)
		_save(String(hour[1]))
	quit(0)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _look(p: Node3D, target: Vector3) -> void:
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	p.reset_physics_interpolation()

func _save(name: String) -> void:
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")
	print("SHOT ", name)
