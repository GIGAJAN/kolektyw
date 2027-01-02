# Pictures of a friend on the folding bike as the OTHER player sees him (#1186), on the allotments by day: from both
# sides, from behind, four quarter-turns of the cranks, leaning in a left and in a right turn, and one whose figure
# carries a plastic bag on foot. A soft fill light hangs by the camera, ONLY in this tool, so that every place where he
# touches the bike can be judged; in the game he is as dark as the place. A host and a guest in one process: the place's own bike is the watcher's, a second, hidden
# one is what the rider drives, so the watcher's bike is moved only by what comes over the line.
#   python godot/tools/quiet.py --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 60 --resolution 1280x720 -s res://tools/net_bike_shot.gd -- <folder, full path>
# The game draws with Forward+; without those two switches a machine with no graphics card falls back to OpenGL, which is
# brighter and less foggy than what players see (in the cloud box also set VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json).
# Writes <folder>/net_bike_*.png. With "cart" after the folder: only the two pictures with the scrap cart on the hook
# (net_bike_cart_side.png, net_bike_cart_turn.png). With "look" (#1237): the pictures to judge his clothes by: side, rear,
# a turn, and the man on foot beside the bike from the front, from behind and close. With "night" as well: 23:30, no fill
# light, only the watcher's own hand torch, as in the game. With "nofill": by day without the fill light. With "close" (#1237): all three friends on foot and in the saddle from
# 0.8 to 1.5 m, shoulders, heads and collars, each with and without the fill light (close_*.png; add "night" for the torch).
# With "shape" (#1237, stage 3): his legs, boots and hip, in the saddle and on foot, each with and without the fill light (<light>_*.png; "night" too). With "polish" (#1237, the rest of stage 3): every picture named in
# _polish_shots(), by day with the fill light (fill_), without (nofill_), or with "night" by torch (night_); "pick:head,hem" = only those whose name has one of these words in it. Needs a window (not --headless). The person's save is not written.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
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
func _shoot(figure: Node3D, off: Vector3, path: String, aim := 0.55) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
	var right := ahead.cross(Vector3.UP)
	var middle := figure.global_position + ahead * aim + Vector3.UP * (1.12 if aim > 0.0 else 0.7)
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
	var args := OS.get_cmdline_user_args()
	gs.state["minutes"] = 1410.0 if args.has("night") else 780.0   # 23:30, or 13:00, light enough to see the pose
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
	var with_cart := OS.get_cmdline_user_args().has("cart")
	if with_cart:
		await _hitch(scene, player, seen, ridden, host, guest)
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
	var jackets: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["PLAYER_COLOURS"]
	_cam = Camera3D.new()
	_cam.fov = 46.0
	scene.add_child(_cam)
	var fill := OmniLight3D.new()   # this tool only: see the head of the file
	fill.light_energy = FILL
	fill.omni_range = 9.0
	fill.omni_attenuation = 0.6
	fill.visible = not (args.has("night") or args.has("nofill"))
	_cam.add_child(fill)
	fill.position = Vector3(0.8, 0.9, 0.0)
	if args.has("night"):
		var torch := player.get_node("Head/Camera3D/Flashlight").duplicate() as SpotLight3D   # as player.gd has set it up
		torch.visible = true
		torch.transform = Transform3D(Basis.IDENTITY, Vector3(0.15, -0.12, 0.0))   # in the hand; the ride had put it on the bar
		_cam.add_child(torch)
	if args.has("close"):
		await _close_shots(scene, figure, fill, args.has("night"), jackets, folder)
		guest.leave()
		host.leave()
		quit(0)
		return
	var remote: Node = seen.get("remote")
	if with_cart:
		await _cart_shots(figure, folder)
		guest.leave()
		host.leave()
		quit(0)
		return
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
	for quarter in 0 if args.has("look") else 4:
		cranks.set("angle", deg_to_rad(-35.0) + quarter * PI / 2.0)   # 0: the right pedal straight ahead
		await _frames(2)
		await _shoot(figure, Vector3(3.3, 1.05, 0.55), folder + "/net_bike_crank_%d.png" % quarter)
	if args.has("polish"):
		await _polish_shots(scene, figure, fill, player, ridden, remote, jackets, folder)
		guest.leave()
		host.leave()
		quit(0)
		return
	if args.has("shape"):
		cranks.set("angle", deg_to_rad(-35.0))   # the right pedal straight ahead, whatever the ride has left
		await _shape_shots(scene, figure, fill, ["torch"] if args.has("night") else ["fill", "nofill"], Palette.from_rgb_int(int(jackets[1]["jacket"])), folder)
		guest.leave()
		host.leave()
		quit(0)
		return
	var usual := figure.figure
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
	if args.has("look"):
		await _foot_shots(scene, figure, Palette.from_rgb_int(int(jackets[1]["jacket"])), folder)
	for turn: Array in [["move_left", 0.5, "/net_bike_turn.png"]] if args.has("look") else [["move_left", 0.5, "/net_bike_turn.png"], ["move_right", -0.4, "/net_bike_front_right.png"]]:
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

# The second friend standing beside the bike, in his long coat.
func _foot_shots(scene: Node, rider: Node3D, jacket: Color, folder: String) -> void:
	var man := BumFigure.create(jacket, BAG_SEED)
	scene.add_child(man)
	man.global_position = rider.global_position + Vector3.LEFT.rotated(Vector3.UP, rider.rotation.y) * 1.2
	man.rotation.y = rider.rotation.y
	await _frames(5)
	man.set_process(false)   # the same moment of his breath before and after
	await _shoot(man, Vector3(-1.1, 1.35, 2.6), folder + "/net_bike_foot_front.png", 0.01)
	await _shoot(man, Vector3(-1.6, 1.35, -2.3), folder + "/net_bike_foot_back.png", 0.01)
	await _shoot(man, Vector3(-0.45, 1.3, 1.35), folder + "/net_bike_foot_close.png", 0.2)
	man.queue_free()

# His legs, boots and hip (#1237, stage 3): whole from where the other pictures are taken, then close. Right = where his right is.
func _shape_shots(scene: Node, rider: Node3D, fill: Light3D, lights: Array, jacket: Color, folder: String) -> void:
	await _frames(420)   # the riding hint has faded by then
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, rider.rotation.y)
	var right := ahead.cross(Vector3.UP)
	var far := func(off: Vector3) -> Vector3: return right * off.x + Vector3.UP * off.y + ahead * off.z
	var legs: Dictionary = rider.figure.get("_ride").get("_legs")
	var man := BumFigure.create(jacket, BAG_SEED)
	scene.add_child(man)
	man.global_position = rider.global_position + Vector3.LEFT.rotated(Vector3.UP, rider.rotation.y) * 1.2
	man.rotation.y = rider.rotation.y
	await _frames(5)
	man.set_process(false)
	for lit: String in lights:
		fill.visible = lit == "fill"
		var to := "%s/%s_" % [folder, lit]
		man.visible = false
		await _shoot(rider, Vector3(-3.3, 1.15, 0.55), to + "side.png")
		await _shoot(rider, Vector3(1.6, 0.6, -2.3), to + "rear34.png")
		await _shoot(rider, Vector3(0.25, 0.85, -2.6), to + "back.png", 0.01)
		await _shoot(rider, Vector3(-0.35, 1.0, 3.3), to + "front.png")
		var boot: Vector3 = (legs[1.0][2] as Node3D).global_position + Vector3.DOWN * 0.03
		await _look_from(boot, far.call(Vector3(0.8, 0.12, 0.0)), to + "pedal_side.png")
		await _look_from(boot, far.call(Vector3(0.6, 0.35, 0.55)), to + "pedal_three.png")
		var hip: Vector3 = ((legs[1.0][0] as Node3D).global_position + (legs[-1.0][0] as Node3D).global_position) / 2.0 + Vector3.DOWN * 0.05
		await _look_from(hip, far.call(Vector3(1.15, 0.05, 0.0)), to + "hip_side.png")
		await _look_from(hip, far.call(Vector3(0.75, -0.02, -0.85)), to + "hip_rear34.png")
		man.visible = true
		await _shoot(man, Vector3(-1.1, 1.35, 2.6), to + "foot_front.png", 0.01)
		await _shoot(man, Vector3(-1.6, 1.35, -2.3), to + "foot_back.png", 0.01)
		rider.visible = false
		man.global_position += ahead * 2.6       # clear of the bike and of the grass beside it
		var boots := man.global_position + Vector3.UP * 0.10
		await _look_from(boots, far.call(Vector3(-0.95, 0.15, 0.0)), to + "boots_side.png")
		await _look_from(boots, far.call(Vector3(0.0, 0.30, 0.95)), to + "boots_front.png")
		await _look_from(boots, far.call(Vector3(-0.65, 0.35, 0.65)), to + "boots_three.png")
		await _look_from(boots, far.call(Vector3(-0.5, 0.35, -0.8)), to + "boots_back.png")
		await _look_from(boots + Vector3.UP * 0.35, far.call(Vector3(1.7, 0.1, 0.0)), to + "legs_side.png")      # the side without the plastic bag
		man.set_speed(1.8)   # mid-step: a knee bent
		man.set("_phase", 2.6)
		man.snap()
		await _look_from(boots + Vector3.UP * 0.35, far.call(Vector3(1.6, 0.1, 0.6)), to + "legs_step.png")
		man.set_speed(0.0)
		man.set_crouched(true)
		man.snap()
		await _look_from(boots + Vector3.UP * 0.35, far.call(Vector3(-1.4, 0.2, 1.1)), to + "legs_crouch.png")
		man.set_crouched(false)
		man.snap()
		man.global_position -= ahead * 2.6
		rider.visible = true
	man.queue_free()

var _pick: PackedStringArray = []
var _lit := ["night"]
var _fill: Light3D
var _to := ""

# One view in every light asked for: <folder>/<light>_<name>.png
func _view(name_: String, at: Vector3, off: Vector3) -> void:
	if not _pick.is_empty() and not Array(_pick).any(func(w: String) -> bool: return name_.contains(w)):
		return
	for lit: String in _lit:
		_fill.visible = lit == "fill"
		await _look_from(at, off, "%s/%s_%s.png" % [_to, lit, name_])

func _polish_shots(scene: Node, rider: NetAvatar, fill: Light3D, player: CharacterBody3D, ridden: Node3D, remote: Node, jackets: Array, folder: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("pick:"):
			_pick = a.trim_prefix("pick:").split(",")
	if not OS.get_cmdline_user_args().has("night"):
		_lit = ["fill", "nofill"]
	_fill = fill
	_to = folder
	await _frames(420)   # the riding hint has faded by then
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, rider.rotation.y)
	var right := ahead.cross(Vector3.UP)
	var far := func(off: Vector3) -> Vector3: return right * off.x + Vector3.UP * off.y + ahead * off.z
	var at := rider.global_position
	var body := rider.figure
	var legs: Dictionary = body.get("_ride").get("_legs")
	var cranks: RefCounted = (rider.get_node("/root").find_child("BikeRide", true, false).get("look") as Node).get_node("Look/Front").get("spins")["cranks"]
	cranks.set("angle", deg_to_rad(-35.0))
	await _frames(2)
	# On the bike, whole: from metres to his right, up, ahead
	await _view("side", at + far.call(Vector3(0, 1.0, 0.55)), far.call(Vector3(-3.1, 0.1, 0.0)))
	await _view("rear34", at + far.call(Vector3(0, 1.0, 0.45)), far.call(Vector3(1.6, 0.1, -2.5)))
	await _view("saddle_side", at + far.call(Vector3(0, 0.86, 0.33)), far.call(Vector3(1.25, 0.02, 0.0)))
	await _view("saddle_rear", at + far.call(Vector3(0, 0.90, 0.30)), far.call(Vector3(0.7, -0.05, -0.95)))
	await _view("tail", at + far.call(Vector3(0, 0.95, 0.25)), far.call(Vector3(-0.35, 0.45, -1.1)))
	var arm: Array = body.get("_ride").get("_arms")[1.0]
	var fist := (arm[2] as Node3D).global_position
	await _view("fist_right", fist, far.call(Vector3(0.65, 0.28, 0.0)))
	await _view("fist_above", fist, far.call(Vector3(0.25, 0.60, -0.35)))
	var shoulders := (body.parts["head"] as Node3D).global_position + Vector3.DOWN * 0.22
	await _view("ride_shoulders_back", shoulders, far.call(Vector3(0.45, 0.35, -1.2)))
	await _view("ride_shoulders_front", shoulders, far.call(Vector3(-0.6, 0.25, 1.1)))
	for quarter in 4:
		cranks.set("angle", deg_to_rad(-35.0) + quarter * PI / 2.0)   # 0: the right pedal straight ahead
		await _frames(2)
		var boot := (legs[1.0][2] as Node3D).global_position + Vector3.DOWN * 0.08 + ahead * 0.05
		await _view("pedal_%d" % quarter, boot, far.call(Vector3(0.62, 0.10, 0.10)))
	# The knee with the patch on it at the top of its turn
	var patched := -float(body.get("_look")["patch_side"])
	cranks.set("angle", deg_to_rad(-35.0) - PI / 2.0 + (PI if patched < 0.0 else 0.0))
	await _frames(2)
	var knee := (legs[patched][1] as Node3D).global_position
	await _view("knee_side", knee, far.call(Vector3(0.75 * patched, 0.15, 0.15)))
	await _view("knee_front", knee, far.call(Vector3(0.35 * patched, 0.25, 0.75)))
	cranks.set("angle", deg_to_rad(-35.0))
	for part: Node3D in [body, rider.get("_label")]:   # net_avatar.gd shows the whole of him again every frame
		part.visible = false
	await _foot_polish(scene, rider, jackets, far)
	for part: Node3D in [body, rider.get("_label")]:
		part.visible = true
	for turn: Array in [["move_left", 0.5, "turn_left"], ["move_right", -0.4, "turn_right"]]:
		if not _pick.is_empty() and not Array(_pick).any(func(w: String) -> bool: return String(turn[2]).contains(w)):
			continue
		player.global_position = START + Vector3.FORWARD * 6.0   # the open part of the path
		player.rotation.y = 0.0
		await _frames(120)
		Input.action_press("move_forward")
		await _frames(55)
		Input.action_press(turn[0])
		await _frames(70)
		print("SHOT %s: friend's bike leans %.1f deg at %.2f m/s, bar %.1f deg" % [turn[0], rad_to_deg(float(remote.get("lean"))), remote.get("speed"), rad_to_deg(float(remote.get("steer")))])
		paused = true   # every light sees the same moment
		rider.set_process(false)
		remote.set_process(false)
		var way := Vector3.FORWARD.rotated(Vector3.UP, rider.rotation.y)
		var beside := way.cross(Vector3.UP)
		await _view(turn[2], rider.global_position + Vector3.UP * 1.0 + way * 0.5, way * 3.2 + beside * float(turn[1]) + Vector3.UP * 0.2)
		await _view(String(turn[2]) + "_back", rider.global_position + Vector3.UP * 1.0 + way * 0.2, way * -2.8 + beside * float(turn[1]) + Vector3.UP * 0.3)
		paused = false
		rider.set_process(true)
		remote.set_process(true)
		Input.action_release(turn[0])
		Input.action_release("move_forward")
		Input.action_press("move_back")
		await _frames(90)
		Input.action_release("move_back")
	# Off the bike and on it again, one drawn frame after the word comes and a second later, all from one place
	if _pick.is_empty() or Array(_pick).any(func(w: String) -> bool: return "dismount".contains(w)):
		player.global_position = START
		player.rotation.y = 0.0
		await _frames(120)
		var eye := rider.global_position + Vector3.UP * 1.0
		for step: Array in [["dismount", "dismount"], ["mount", "mount"]]:
			if step[0] == "mount":
				ridden.call("mount", player)
			else:
				ridden.call("dismount")
			for i in 240:
				if rider.riding == (step[0] == "mount"):
					break
				await process_frame
			paused = true
			rider.set_process(false)
			await _view("%s_first" % step[1], eye, far.call(Vector3(-0.9, 0.2, 3.3)))
			paused = false
			rider.set_process(true)
			await _frames(60)
			(ridden.get("look") as Node3D).visible = false
			await _view("%s_later" % step[1], eye, far.call(Vector3(-0.9, 0.2, 3.3)))

# The same man on foot, on the open path, and the brown friend for the torn hem (#1249: seen best on him).
func _foot_polish(scene: Node, rider: Node3D, jackets: Array, far: Callable) -> void:
	var spot := rider.global_position + (far.call(Vector3(-1.2, 0.0, 2.6)) as Vector3)
	var man := await _stand(scene, rider, Palette.from_rgb_int(int(jackets[1]["jacket"])), BAG_SEED, spot)
	await _view("foot_front", spot + Vector3.UP * 0.95, far.call(Vector3(-1.1, 0.35, 2.6)))
	await _view("foot_back", spot + Vector3.UP * 0.95, far.call(Vector3(-1.6, 0.35, -2.3)))
	var boots := spot + Vector3.UP * 0.10
	await _view("boots_side", boots, far.call(Vector3(-0.95, 0.10, 0.0)))
	await _view("boots_three", boots, far.call(Vector3(-0.65, 0.30, 0.65)))
	var head := man.parts["head"] as Node3D
	var face := head.global_position + Vector3.DOWN * 0.02
	for q: Array in [["front", 0.0], ["three", 0.8], ["right", PI / 2.0], ["back", PI], ["left", -PI / 2.0]]:
		await _view("head_%s" % q[0], face, far.call(Vector3(sin(q[1]), 0.0, cos(q[1])) * 0.8))
	var shoulders := head.global_position + Vector3.DOWN * 0.22
	await _view("shoulders_front", shoulders, far.call(Vector3(-0.3, 0.25, 1.2)))
	await _view("shoulders_back", shoulders, far.call(Vector3(0.4, 0.35, -1.2)))
	await _view("shoulders_above", shoulders, far.call(Vector3(0.7, 0.85, 0.35)))
	await _view("hem_low", spot + Vector3.UP * 0.80, far.call(Vector3(-0.5, -0.45, -1.1)))
	man.set_speed(4.0)   # the walk of player.json
	for i in 4:
		man.set("_phase", i * PI / 2.0)
		man.snap()
		await _view("walk_%d" % i, spot + Vector3.UP * 0.75, far.call(Vector3(1.9, 0.0, 0.5)))
	for speed: float in [1.8, 4.0]:      # both steps from the side, the camera still: how much his head goes up and down
		man.set_speed(speed)
		for i in 8:
			man.set("_phase", i * PI / 4.0)
			man.snap()
			await _view("bob_%d_%d" % [roundi(speed * 10.0), i], spot + Vector3.UP * 0.95, far.call(Vector3(2.9, 0.0, 0.0)))
	man.set_speed(0.0)
	man.set_crouched(true)
	man.snap()
	await _view("crouch", spot + Vector3.UP * 0.6, far.call(Vector3(-1.9, 0.3, 1.2)))
	man.set_crouched(false)
	man.snap()
	# Across a slope of 8 degrees, steeper than any ground of the allotments (their paths and beds are level): his feet stay level
	var ramp := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(1.6, 0.3, 1.2)
	ramp.mesh = slab
	ramp.material_override = Palette.material("concrete_dark")
	scene.add_child(ramp)
	ramp.global_transform = Transform3D(Basis(far.call(Vector3(0, 0, 1)), deg_to_rad(8.0)) * Basis(Vector3.UP, rider.rotation.y), spot + Vector3.UP * 0.05)
	man.global_position = spot + Vector3.UP * (0.05 + 0.15 / cos(deg_to_rad(8.0)))
	await _view("slope", man.global_position + Vector3.UP * 0.1, far.call(Vector3(-0.3, 0.25, 1.1)))
	ramp.queue_free()
	man.queue_free()
	# All three from behind, crouched (rump) and upright (tail), as somebody standing and somebody crouching there sees them
	for i in 3:
		man = await _stand(scene, rider, Palette.from_rgb_int(int(jackets[i]["jacket"])), (i + 1) * 7919 + i, spot)
		for pose: String in ["rump", "tail"]:
			man.set_crouched(pose == "rump")
			man.snap()
			for side: float in [-30.0, 0.0, 30.0]:
				for up: Array in [["stood", 0.75], ["low", 0.05]]:
					await _view("%s_%s_%s_%d" % [pose, ["brown", "green", "brick"][i], up[0], roundi(side)], spot + Vector3.UP * (0.6 if pose == "rump" else 0.75), far.call(Vector3(sin(deg_to_rad(side)) * 1.5, up[1], -cos(deg_to_rad(side)) * 1.5)))
			await _view("%s_%s_front" % [pose, ["brown", "green", "brick"][i]], spot + Vector3.UP * 0.6, far.call(Vector3(-0.6, 0.3, 1.5)))
		man.queue_free()
	man = await _stand(scene, rider, Palette.from_rgb_int(int(jackets[0]["jacket"])), 7919, spot)
	var hem := spot + Vector3.UP * 0.82
	for deg: float in [0.0, 35.0, -35.0, 55.0]:
		var away := deg_to_rad(deg)
		await _view("hem_stand_%d" % deg, hem, (far.call(Vector3(sin(away), 0.0, -cos(away))) as Vector3) * 2.0 + Vector3.UP * 0.45)
		await _view("hem_crouched_%d" % deg, hem, (far.call(Vector3(sin(away), 0.0, -cos(away))) as Vector3) * 1.2 + Vector3.UP * 0.25)   # the one who looks is crouching
	man.queue_free()

func _stand(scene: Node, rider: Node3D, jacket: Color, look_seed: int, spot: Vector3) -> BumFigure:
	var man := BumFigure.create(jacket, look_seed)
	scene.add_child(man)
	man.global_position = spot
	man.rotation.y = rider.rotation.y
	await _frames(5)
	man.set_process(false)
	return man

# Close to each of the three friends (#1237): textures judged from where a player stands beside him.
func _close_shots(scene: Node, rider: Node3D, fill: Light3D, night: bool, jackets: Array, folder: String) -> void:
	rider.visible = false
	await _frames(420)   # the riding hint has faded by then
	for i in 3:
		var man := BumFigure.create(Palette.from_rgb_int(int(jackets[i]["jacket"])), (i + 1) * 7919 + i)
		scene.add_child(man)
		man.global_position = rider.global_position + Vector3.FORWARD * 1.5
		man.rotation.y = rider.rotation.y
		await _frames(5)
		man.set_process(false)
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, man.rotation.y)
		var right := ahead.cross(Vector3.UP)
		var head := man.parts["head"] as Node3D
		for lit: String in ["torch"] if night else ["fill", "nofill"]:
			fill.visible = lit == "fill"
			var name_ := "%s/close_%s_%s_" % [folder, ["brown", "green", "brick"][i], lit]
			for side: float in [-1.0, 1.0]:
				var tag := "right" if side > 0.0 else "left"
				var shoulder := (man.parts["armL" if side > 0.0 else "armR"] as Node3D).global_position
				for far: float in [1.0, 1.5]:
					await _look_from(shoulder, (right * side + Vector3.UP * 0.30).normalized() * far, name_ + "%s_side_%d.png" % [tag, far * 100.0])
					await _look_from(shoulder, (right * side * 0.6 + ahead * 0.25 + Vector3.UP).normalized() * far, name_ + "%s_above_%d.png" % [tag, far * 100.0])
			var face := head.global_position + Vector3.DOWN * 0.02
			for q: Array in [["front", 0.0], ["three", 0.9], ["right", PI / 2.0], ["left", -PI / 2.0]]:
				await _look_from(face, (ahead * cos(q[1]) + right * sin(q[1])) * 0.8, name_ + "head_%s.png" % q[0])
			for q: Array in [["front", 0.15, 0.25], ["three", 0.9, 0.35], ["side", 1.5, 0.45], ["back", 2.6, 0.55]]:
				await _look_from(head.global_position + Vector3.DOWN * 0.14, (ahead * cos(q[1]) + right * sin(q[1]) + Vector3.UP * q[2]).normalized() * 1.0, name_ + "collar_%s.png" % q[0])
			man.set_riding(true)
			for side: float in [-1.0, 1.0]:
				var tag := "right" if side > 0.0 else "left"
				var joint := man.global_position + Vector3.UP * 0.95 + ahead * 0.35 + right * side * 0.15
				await _look_from(joint, (right * side + ahead * 0.5 + Vector3.UP * 0.7).normalized() * 1.5, name_ + "ride_%s.png" % tag)
				await _look_from(joint, (right * side * 0.5 + Vector3.UP).normalized() * 1.3, name_ + "ride_above_%s.png" % tag)
			man.set_riding(false)
		man.queue_free()
		await process_frame

func _look_from(at: Vector3, off: Vector3, path: String) -> void:
	_cam.global_position = at + off
	_cam.look_at(at)
	_cam.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

# The rider takes a cart of his own and hooks it on, at the start; the watcher gets his own copy of it from the room.
# Two computers in one world: the watcher's cart is no solid thing here, the rider's is not seen.
func _hitch(scene: Node, player: CharacterBody3D, seen: Node3D, ridden: Node3D, host: Node, guest: Node) -> void:
	var at := Transform3D(Basis(Vector3.UP, PI / 2.0), START + Vector3.FORWARD * 3.0)
	for bike: Node3D in [seen, ridden]:
		bike.call("stand_at", at)
	(seen.call("_solid_shape") as CollisionShape3D).disabled = true
	var carts := []
	for net: Node in [host, guest]:
		var cart := Cart.placed("plots") as CharacterBody3D
		cart.set("net_loot", net.loot)
		cart.set("gs_node", net.state_sync.gs)
		net.state_sync.gs.state["cart"] = {}
		cart.set("spot_override", {"pos": [at.origin.x, 0.02, at.origin.z + 2.3], "yawDeg": 0.0})
		scene.add_child(cart)
		carts.append(cart)
	var driven: CharacterBody3D = carts[0]
	(carts[1] as CharacterBody3D).collision_layer = 0
	driven.visible = false
	(driven.get("_load_view") as Node3D).visible = false
	await _frames(20)
	player.global_position = driven.call("handle_spot")
	player.rotation.y = 0.0
	await _frames(10)
	driven.call("_on_handle")
	await _frames(10)
	ridden.call("_on_used")
	await _frames(30)
	if driven.get("hitch") != ridden or (carts[1] as Node).get("hitch") != seen:
		print("SHOT FAIL: not hitched (%s / %s, %s)" % [driven.get("hitch"), (carts[1] as Node).get("hitch"), ridden.get("last_note")])
		quit(1)

# From the side while he rides straight (whichever side nothing stands on), and from behind and above in a turn.
func _cart_shots(figure: Node3D, folder: String) -> void:
	Input.action_press("move_forward")
	await _frames(230)   # the riding hint has faded by now
	var side := 3.8
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
	var right := ahead.cross(Vector3.UP)
	var from := figure.global_position - ahead * 0.9 + Vector3.UP * 1.0
	var ray := PhysicsRayQueryParameters3D.create(from, from + right * side + Vector3.UP * 0.6, 1)
	if not root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		side = -side
	await _shoot(figure, Vector3(side, 1.7, -0.7), folder + "/net_bike_cart_side.png", -0.55)
	Input.action_press("move_left")
	await _frames(130)
	print("SHOT turn: friend's bike leans %.1f deg" % rad_to_deg(float(current_scene.get_node("BikeRide").get("remote").get("lean"))))
	await _shoot(figure, Vector3(0.3, 4.3, -4.6), folder + "/net_bike_cart_turn.png", -0.7)
	Input.action_release("move_left")
	Input.action_release("move_forward")
