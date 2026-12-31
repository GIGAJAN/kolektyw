# Pictures of a friend on the folding bike as the OTHER player sees him (#1186), on the allotments by day: from both
# sides, from behind, four quarter-turns of the cranks, leaning in a left and in a right turn, and one whose figure
# carries a plastic bag on foot. A soft fill light hangs by the camera, ONLY in this tool, so that every place where he
# touches the bike can be judged; in the game he is as dark as the place. A host and a guest in one process: the place's own bike is the watcher's, a second, hidden
# one is what the rider drives, so the watcher's bike is moved only by what comes over the line.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/net_bike_shot.gd -- <folder, full path>
# Writes <folder>/net_bike_*.png. Needs a window (not --headless). The person's save is not written.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RideBike := preload("res://scripts/ride_bike.gd")
const FILL := 1.6
const BAG_SEED := 2 * 7919 + 1   # as net_avatar.gd dresses the second friend: he carries the bag on foot
const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it

var _cam: Camera3D

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

# Nothing is drawn while the ride goes on, only the last few frames before a picture: many times quicker without a
# graphics card. Needs --fixed-fps 60 (undrawn frames are very short).
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true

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
	var middle := figure.global_position + ahead * 0.55 + Vector3.UP * 1.12
	_cam.global_position = figure.global_position + ahead * off.z + right * off.x + Vector3.UP * off.y
	_cam.look_at(middle)
	_cam.make_current()
	for i in 3:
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
	_cam.fov = 46.0
	scene.add_child(_cam)
	var fill := OmniLight3D.new()   # this tool only: see the head of the file
	fill.light_energy = FILL
	fill.omni_range = 9.0
	fill.omni_attenuation = 0.6
	_cam.add_child(fill)
	fill.position = Vector3(0.8, 0.9, 0.0)
	var remote: Node = seen.get("remote")
	Input.action_press("move_forward")
	await _frames(200)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _frames(90)
	Input.action_release("move_back")
	await _frames(90)
	# Standing on both sides; the cranks are turned by hand here, a quarter at a time.
	await _shoot(figure, Vector3(-3.3, 1.15, 0.55), folder + "/net_bike_side.png")
	await _shoot(figure, Vector3(3.3, 1.15, 0.55), folder + "/net_bike_far_side.png")
	await _shoot(figure, Vector3(1.6, 0.6, -2.3), folder + "/net_bike_rear34.png")
	var cranks: RefCounted = (seen.get("look") as Node).get_node("Look/Front").get("spins")["cranks"]
	for quarter in 4:
		cranks.set("angle", deg_to_rad(-35.0) + quarter * PI / 2.0)   # 0: the right pedal straight ahead
		await _frames(2)
		await _shoot(figure, Vector3(3.3, 1.05, 0.55), folder + "/net_bike_crank_%d.png" % quarter)
	var usual := figure.figure
	var jackets: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["PLAYER_COLOURS"]
	var carrier := BumFigure.create(Palette.from_rgb_int(int(jackets[1]["jacket"])), BAG_SEED)   # the second friend's green
	figure.add_child(carrier)
	figure.figure = carrier
	carrier.set_riding(true)
	usual.visible = false
	await _frames(3)
	await _shoot(figure, Vector3(-2.1, 1.35, 2.7), folder + "/net_bike_bag.png")
	usual.visible = true
	figure.figure = usual
	carrier.queue_free()
	for turn: Array in [["move_left", 0.5, "/net_bike_turn.png"], ["move_right", -0.4, "/net_bike_front_right.png"]]:
		if turn[0] == "move_right":   # back to the open part of the path
			player.global_position = START + Vector3.FORWARD * 6.0
			player.rotation.y = 0.0
			await _frames(120)
		Input.action_press("move_forward")
		await _frames(55)
		Input.action_press(turn[0])
		await _frames(70)
		print("SHOT %s: friend's bike leans %.1f deg at %.2f m/s" % [turn[0], rad_to_deg(float(remote.get("lean"))), remote.get("speed")])
		await _shoot(figure, Vector3(turn[1], 1.25, 3.9), folder + turn[2])
		Input.action_release(turn[0])
		Input.action_release("move_forward")
		Input.action_press("move_back")
		await _frames(90)
		Input.action_release("move_back")
	guest.leave()
	host.leave()
	quit(0)
