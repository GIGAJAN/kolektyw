# Two pictures of a friend on the folding bike as the OTHER player sees him (#1186), on the allotments by day: from the
# side, and leaning in a turn. A host and a guest in one process: the place's own bike is the watcher's, a second, hidden
# one is what the rider drives, so the watcher's bike is moved only by what comes over the line.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/net_bike_shot.gd -- <folder, full path>
# Writes <folder>/net_bike_side.png and net_bike_turn.png. Needs a window (not --headless). The person's save is not written.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RideBike := preload("res://scripts/ride_bike.gd")
const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it

var _cam: Camera3D

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://shot_bikenet_%s.json" % label
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	return n

# From the friend's figure: `off` = metres to its right (minus = left), up, ahead of it.
func _shoot(figure: Node3D, off: Vector3, path: String) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
	var right := ahead.cross(Vector3.UP)
	var middle := figure.global_position + ahead * 0.55 + Vector3.UP * 0.95
	_cam.global_position = figure.global_position + ahead * off.z + right * off.x + Vector3.UP * off.y
	_cam.look_at(middle)
	_cam.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
	else:
		print("SHOT %s" % path)

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.save_path = "user://shot_save.json"
	gs.state["minutes"] = 780.0   # 13:00, light enough to see the pose
	gs.state["cart_repaired"] = false
	await process_frame
	var host := _make("HostSide")
	var guest := _make("GuestSide")
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"])
	host.host("Rowerzysta")
	guest.join("127.0.0.1:%d" % port, "Kolega")
	while not guest.online or host.players.size() < 2:
		await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(30)
	var seen := scene.get_node("BikeRide")
	seen.set("net_bike", guest.bike)
	var ridden := RideBike.stand(scene, (seen.get("look") as Node3D).global_transform)
	ridden.set("net_bike", host.bike)
	host.get_node("NetView").send_local = true
	if not ridden.call("mount", player):
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	(ridden.get("look") as Node3D).visible = false   # the rider's own copy: in a real game it is on his computer only
	player.global_position = START
	player.rotation.y = 0.0
	await _frames(120)
	var figure := guest.get_node("NetView").avatars.get(1) as NetAvatar
	(figure.get("_body") as CollisionObject3D).collision_layer = 0
	for mesh in player.find_children("*", "MeshInstance3D", true, false):
		if not (ridden.get("look") as Node).is_ancestor_of(mesh):
			(mesh as MeshInstance3D).visible = false
	_cam = Camera3D.new()
	_cam.fov = 50.0
	scene.add_child(_cam)
	Input.action_press("move_forward")
	await _frames(200)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _frames(90)
	Input.action_release("move_back")
	await _frames(90)
	await _shoot(figure, Vector3(-3.6, 1.35, 0.55), folder + "/net_bike_side.png")
	Input.action_press("move_forward")
	await _frames(55)
	Input.action_press("move_left")
	await _frames(70)
	print("SHOT turning: friend's bike leans %.1f deg at %.2f m/s" % [rad_to_deg(float(seen.get("remote").get("lean"))), seen.get("remote").get("speed")])
	await _shoot(figure, Vector3(0.6, 1.3, 4.4), folder + "/net_bike_turn.png")
	guest.leave()
	host.leave()
	quit(0)
