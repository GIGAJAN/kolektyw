# Is walking smooth on screen (#1076)? Walks the real player straight ahead and reads the camera in every drawn frame.
# Head bob off: even steps forward, no vertical ticks, always on the floor, hands rigid with the view. Head bob on: one dip per
# footstep, a small and slow one (before #1076 it went up and down 5 times a second walking and 8 times sprinting).
# Prints MOVE SMOOTH OK.
#   godot --headless --path godot -s res://test/move_smooth_test.gd --fixed-fps 144   (one drawn rate per run)
#   ... -- rate=75     the real clock, capped at 75 drawn frames a second      -- place=plots|depot6   in a real place
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")

var _player: CharacterBody3D
var _rec := false
var _rows: Array = []
var _fails: Array[String] = []

const EVEN := 0.03          # forward speed in any frame may differ this much from the mean
const TICK_M := 0.001       # bob off: the most the view may move up or down in one frame
const HANDS_M := 0.0005     # the hands camera against the view
const BOB_SPEED := 0.7      # bob on: the fastest the view may go up or down, m/s
const BOB_HEIGHT := 0.055   # ... and the most between its lowest and highest

class Probe:
	extends Node
	var test: Object
	func _process(delta: float) -> void:
		test.sample(delta)

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_run()

func sample(delta: float) -> void:
	if not _rec:
		return
	var cam: Camera3D = _player.get("_camera")
	var hands: Camera3D = _player.get("_hands_cam")
	_rows.append({"d": delta, "p": cam.global_position, "yaw": cam.global_rotation.y, "body": _player.global_position,
		"floor": _player.is_grounded(), "step": _player.step_progress(), "hands": cam.global_position.distance_to(hands.global_position),
		"f": Engine.get_physics_interpolation_fraction(), "t": Engine.get_physics_frames()})

func _run() -> void:
	var rate := 0
	var place := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("rate="):
			rate = int(a.substr(5))
		elif a.begins_with("place="):
			place = a.substr(6)
	Engine.max_fps = rate
	await process_frame
	var world: Node3D
	if place == "":
		world = Node3D.new()
		var floor_body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(400, 1, 400)
		floor_body.add_child(shape)
		floor_body.position.y = -0.5
		world.add_child(floor_body)
		_player = PlayerScene.instantiate()
		world.add_child(_player)
		root.add_child(world)
	else:
		root.get_node("Places").set("autostart", false)
		root.get_node("Menu").queue_free()
		world = (load("res://scenes/places/%s.tscn" % place) as PackedScene).instantiate()
		root.add_child(world)
		_player = world.get_node("Player")
	var probe := Probe.new()
	probe.test = self
	probe.process_priority = 1000
	root.add_child(probe)
	for i in 60:
		await physics_frame
	if place != "":   # a clear straight strip of each place (walking towards -Z)
		_player.global_position = {"plots": Vector3(-50, 0.05, 8), "depot6": Vector3(0, 0.05, 55)}[place]
		_player.rotation.y = 0.0
		_player.set_process_input(false)
		for i in 30:
			await physics_frame
	print("tick %d/s, jitter_fix %.2f, rate %s, place '%s'" % [Engine.physics_ticks_per_second, Engine.physics_jitter_fix, rate, place])
	for gait in ["walk", "sprint"]:
		for bob: float in [0.0, 1.0]:
			Engine.set_meta("bob_scale", bob)
			if place == "":
				_player.global_position = Vector3(0, 0.01, 150)
			_player.rotation.y = 0.0
			_player.velocity = Vector3.ZERO
			_player.set("_stamina", 1.0)
			var start := _player.global_position
			for i in 20:
				await physics_frame
			if gait == "sprint":
				Input.action_press("sprint")
			Input.action_press("move_forward")
			for i in 40:
				await physics_frame
			_rows.clear()
			_rec = true
			for i in 180:
				await physics_frame
			_rec = false
			Input.action_release("move_forward")
			Input.action_release("sprint")
			_report("%s bob=%d" % [gait, int(bob)])
			_player.global_position = start
			_player.reset_physics_interpolation()
	if _fails.is_empty():
		print("MOVE SMOOTH OK")
	else:
		print("MOVE SMOOTH FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _report(name: String) -> void:
	var step: Array[float] = []   # speed seen in each drawn frame: horizontal camera travel / frame time
	var vert := 0.0
	var off := 0
	var hands_lo := 1e9
	var hands_hi := 0.0
	var yaw := 0.0
	for i in range(1, _rows.size()):
		var a: Dictionary = _rows[i - 1]
		var b: Dictionary = _rows[i]
		var d: Vector3 = b["p"] - a["p"]
		step.append(Vector2(d.x, d.z).length() / float(b["d"]))
		vert = maxf(vert, absf(d.y))
		yaw = maxf(yaw, absf(angle_difference(a["yaw"], b["yaw"])))
		off += 0 if b["floor"] else 1
		hands_lo = minf(hands_lo, b["hands"])
		hands_hi = maxf(hands_hi, b["hands"])
	var mean := 0.0
	for s in step:
		mean += s
	mean /= step.size()
	var dev := 0.0
	var sq := 0.0
	var still := 0
	for s in step:
		dev = maxf(dev, absf(s - mean) / mean)
		sq += pow((s - mean) / mean, 2.0)
		still += 1 if s < mean * 0.2 else 0
	# The bob: how fast, how high, and how many dips for each footstep.
	var lo := 1e9
	var hi := -1e9
	var fast := 0.0
	var feet := 0
	var dips := 0
	for i in _rows.size():
		var y: float = (_rows[i]["p"] as Vector3).y
		lo = minf(lo, y)
		hi = maxf(hi, y)
		if i > 0:
			fast = maxf(fast, absf(y - (_rows[i - 1]["p"] as Vector3).y) / float(_rows[i]["d"]))
			feet += 1 if _rows[i]["step"] < _rows[i - 1]["step"] - 0.5 else 0
		if i > 0 and i < _rows.size() - 1 and y < (_rows[i - 1]["p"] as Vector3).y and y <= (_rows[i + 1]["p"] as Vector3).y:
			dips += 1
	var per_step := float(dips) / maxi(feet, 1)
	print("%-13s frames %4d  speed %.2f  dev max %5.1f %%  still %2d  vert/frame %4.1f mm  bob %4.1f cm %4.2f m/s %.2f dips/step  air %d  hands %.2f mm  yaw %.3f" % [
		name, step.size(), mean, dev * 100.0, still, vert * 1000.0, (hi - lo) * 100.0, fast, per_step, off, (hands_hi - hands_lo) * 1000.0, rad_to_deg(yaw)])
	_check(dev <= EVEN, "%s: forward steps uneven by %.1f %%" % [name, dev * 100.0])
	_check(off == 0, "%s: %d frames off the floor" % [name, off])
	_check(hands_hi - hands_lo <= HANDS_M, "%s: hands move %.2f mm against the view" % [name, (hands_hi - hands_lo) * 1000.0])
	if name.ends_with("bob=0"):
		_check(vert <= TICK_M, "%s: the view ticks %.1f mm up or down" % [name, vert * 1000.0])
	else:
		_check(fast <= BOB_SPEED, "%s: the view shakes up and down at %.2f m/s (most %.2f)" % [name, fast, BOB_SPEED])
		_check(hi - lo <= BOB_HEIGHT, "%s: bob %.1f cm high (most %.1f)" % [name, (hi - lo) * 100.0, BOB_HEIGHT * 100.0])
		_check(absf(per_step - 1.0) <= 0.3, "%s: %.2f dips per footstep (want 1)" % [name, per_step])
	if OS.has_environment("SMOOTH_DUMP"):
		for i in range(1, 16):
			var a: Dictionary = _rows[i - 1]
			var b: Dictionary = _rows[i]
			print("  tick %d f %.3f delta %.4f  cam step %.4f  body z %.4f y %.4f  cam y %.4f" % [b["t"], b["f"], b["d"], (b["p"] - a["p"]).length(), b["body"].z, b["body"].y, b["p"].y])
