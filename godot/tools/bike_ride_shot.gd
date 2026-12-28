# Two pictures from the saddle on the allotments at night (#1178): riding straight up the main path, and in a leaning turn.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_ride_shot.gd -- <folder, full path> [pitch=deg] [head=deg] [key=move_left] [eye=m] [back=m] [outside=1]
# Writes <folder>/bike_ride_straight.png and bike_ride_turn.png. Needs a window (not --headless). The person's save is not written.
# pitch, head: where the head looks. eye, back: try another eyeHeight / seatBackM without touching data/bike.json.
# outside=1: seen by a camera riding along beside the bike, to check the model under the rider (wheels on the ground, the lean).
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it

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
	await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(30)
	var bike := scene.get_node("BikeRide")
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
