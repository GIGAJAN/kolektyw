# Measures how the player's body moves (speeds, stops, jumps, climbs, crouch, lean, camera) in a small world built in code.
# Used by move_profile_test.gd, which runs it for both movement profiles (data/player.json, moveProfile).
extends RefCounted

const PlayerScene := preload("res://scenes/player.tscn")
const GameData := preload("res://scripts/game_data.gd")
const DT := 1.0 / 60.0

var tree: SceneTree
var world: Node3D
var player: CharacterBody3D

func _init(t: SceneTree) -> void:
	tree = t

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	world.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _release() -> void:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_ALT, KEY_CTRL, KEY_SPACE, KEY_C]:
		_key(k, false)

func _place(at: Vector3, settle := 30) -> void:
	_release()
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	player.set("_crouch_toggle", false)
	player.set("_stamina", 1.0)
	player.set("_winded", false)
	await _ticks(settle)

func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()

func _head_y() -> float:
	return (player.get_node("Head") as Node3D).position.y

# Build the world and a player with the given movement profile.
func open(profile: String) -> void:
	Engine.set_meta("move_profile", profile)
	Input.use_accumulated_input = false
	world = Node3D.new()
	tree.root.add_child(world)
	_box(Vector3(0, -0.5, 0), Vector3(600, 1, 600))
	for i in 13:   # ledges 1.0 .. 2.2 m, fronts at z = -1.5
		var h := 1.0 + i * 0.1
		_box(Vector3(20 + i * 6, h * 0.5, -3.5), Vector3(4, h, 4))
	_box(Vector3(14, 0.3, -3.5), Vector3(4, 0.6, 4))   # a 0.6 m ledge
	var steps := [0.3, 0.4, 0.45, 0.5]
	for i in steps.size():
		_box(Vector3(-20 - i * 6, steps[i] * 0.5, -3.5), Vector3(4, steps[i], 4))
	_box(Vector3(-60, 0.5, 0), Vector3(4, 1, 4))   # a platform to walk off (edge at x = -58)
	_box(Vector3(-70, 1.0, 0), Vector3(4, 2, 4))   # a 2 m drop
	player = PlayerScene.instantiate()
	world.add_child(player)
	await _ticks(10)

func close() -> void:
	_release()
	world.queue_free()
	await _ticks(2)
	Engine.remove_meta("move_profile")

# Seconds until the speed is within 5 % of `want`.
func _time_to(want: float) -> float:
	for i in 180:
		await tree.physics_frame
		if absf(_speed() - want) <= want * 0.05:
			return (i + 1) * DT
	return -1.0

func measure() -> Dictionary:
	var m := {}
	var cfg: Dictionary = player.get("_cfg")
	var walk := float(cfg["walkSpeed"])
	var run := float(cfg["runSpeed"])
	for g: Array in [["walk", walk], ["run", run]]:
		await _place(Vector3(0, 0.01, 200))
		if g[0] == "run":
			_key(KEY_SHIFT, true)
		_key(KEY_W, true)
		m[g[0] + "_speed_up_s"] = await _time_to(g[1])
		await _ticks(30)
		m[g[0] + "_speed"] = _speed()
		var z := player.global_position.z
		var y0 := _head_y()
		_release()
		var t := 0
		while _speed() > 0.05 and t < 120:
			await tree.physics_frame
			t += 1
		m[g[0] + "_stop_s"] = t * DT
		m[g[0] + "_stop_m"] = absf(player.global_position.z - z)
		var low := 0.0
		for i in 30:
			await tree.physics_frame
			low = maxf(low, -(player.get_node("Head") as Node3D).position.z)
		m[g[0] + "_stop_dip_m"] = low
	# Reverse: walking forward, then S.
	await _place(Vector3(0, 0.01, 200))
	_key(KEY_W, true)
	await _ticks(40)
	_key(KEY_W, false)
	_key(KEY_S, true)
	var rt := -1.0
	for i in 120:
		await tree.physics_frame
		if player.velocity.z >= walk * 0.95:
			rt = (i + 1) * DT
			break
	m["reverse_s"] = rt
	for g: Array in [["strafe_share", KEY_D], ["back_share", KEY_S]]:
		await _place(Vector3(0, 0.01, 200))
		_key(g[1], true)
		await _ticks(40)
		m[g[0]] = _speed() / walk
	# Roll into a strafe.
	await _place(Vector3(0, 0.01, 200))
	_key(KEY_D, true)
	await _ticks(60)
	m["strafe_roll_deg"] = absf(rad_to_deg((player.get_node("Head") as Node3D).rotation.z))
	await _jumps(m, walk)
	await _climbs(m)
	await _crouch_lean(m, cfg)
	await _camera_feel(m)
	return m

func _air(start: Vector3, keys: Array, keys_in_air: Array) -> Dictionary:
	await _place(start)
	for k in keys:
		_key(k, true)
	if not keys.is_empty():
		await _ticks(40)
	var from := player.global_position
	_key(KEY_SPACE, true)
	await _ticks(1)
	_key(KEY_SPACE, false)
	for k in keys_in_air:
		_key(k, true)
	var top := 0.0
	var dip := 0.0
	var eye := _head_y()
	var left := false
	var landed := 0
	for i in 150:
		await tree.physics_frame
		top = maxf(top, player.global_position.y - from.y)
		if not player.is_on_floor():
			left = true
		elif left:
			landed = i
			break
	var there := player.global_position
	_release()
	return {"top": top, "far": Vector2(there.x - from.x, there.z - from.z).length(), "side": absf(there.x - from.x), "air": (landed + 1) * DT}

func _jumps(m: Dictionary, walk: float) -> void:
	var j: Dictionary = await _air(Vector3(0, 0.01, 200), [], [])
	m["jump_height_m"] = j["top"]
	m["air_time_s"] = j["air"]
	j = await _air(Vector3(0, 0.01, 200), [], [KEY_D])
	m["air_sideways_m"] = j["side"]
	j = await _air(Vector3(0, 0.01, 200), [KEY_W], [])
	m["jump_walk_m"] = j["far"]
	j = await _air(Vector3(0, 0.01, 200), [KEY_SHIFT, KEY_W], [])
	m["jump_run_m"] = j["far"]
	# Coyote time: the longest time after leaving a platform that Space still jumps.
	var best := 0.0
	for n in range(1, 16):
		await _place(Vector3(-60, 1.01, 0))
		player.global_position = Vector3(-57, 1.0, 0)
		await _ticks(n)
		_key(KEY_SPACE, true)
		await _ticks(1)
		_key(KEY_SPACE, false)
		if player.velocity.y > 2.0:
			best = n * DT
	m["coyote_s"] = best
	# Jump buffer: the longest time before landing that a press is still remembered.
	var buffer := 0.0
	for early in range(1, 16):
		await _place(Vector3(0, 0.01, 200))
		_key(KEY_SPACE, true)
		await _ticks(1)
		_key(KEY_SPACE, false)
		var land := int(round(float(m["air_time_s"]) / DT))
		await _ticks(land - 1 - early)
		_key(KEY_SPACE, true)
		await _ticks(1)
		_key(KEY_SPACE, false)
		await _ticks(early + 4)
		if not player.is_on_floor():
			buffer = early * DT
		await _ticks(60)
	m["jump_buffer_s"] = buffer

# One Space facing the box at x: did we end on top, and how long did the climb take?
func _climb(x: float, h: float) -> float:
	await _place(Vector3(x, 0.01, -1.1))
	_key(KEY_SPACE, true)
	var busy := 0
	for i in 120:
		await tree.physics_frame
		if player.get("_ledge").get("active"):
			busy += 1
		if i == 5:
			_key(KEY_SPACE, false)
	if absf(player.global_position.y - h) > 0.05:
		return -1.0
	return busy * DT

func _climbs(m: Dictionary) -> void:
	var highest := 0.0
	for i in 13:
		var h := 1.0 + i * 0.1
		var t := await _climb(20 + i * 6, h)
		if t >= 0.0:
			highest = h
			if i == 0:
				m["climb_1.0_s"] = t
			if i == 8:
				m["climb_1.8_s"] = t
	m["climb_highest_m"] = highest
	m["climb_0.6_s"] = await _climb(14, 0.6)
	# The highest thing walked onto without Space.
	var step := 0.0
	var steps := [0.3, 0.4, 0.45, 0.5]
	for i in steps.size():
		await _place(Vector3(-20 - i * 6, 0.01, 0))
		_key(KEY_W, true)
		await _ticks(60)
		_release()
		if absf(player.global_position.y - steps[i]) < 0.05:
			step = steps[i]
	m["auto_step_m"] = step

func _crouch_lean(m: Dictionary, cfg: Dictionary) -> void:
	var stand := float(cfg["eyeHeight"])
	var low := float(cfg["crouchEyeHeight"])
	await _place(Vector3(0, 0.01, 200))
	for g: Array in [["crouch_in_s", low], ["crouch_out_s", stand]]:
		_key(KEY_C, true)
		var t := -1.0
		for i in 120:
			await tree.physics_frame
			if absf(_head_y() - float(g[1])) <= (stand - low) * 0.1:
				t = (i + 1) * DT
				break
		m[g[0]] = t
		_key(KEY_C, false)
		await _ticks(30)
	_key(KEY_C, true)
	_key(KEY_W, true)
	await _ticks(60)
	m["crouch_speed"] = _speed()
	for g: Array in [["lean_side", KEY_D], ["lean_fwd", KEY_W]]:
		await _place(Vector3(0, 0.01, 200))
		var at: Vector3 = player.call("head_world_position")
		_key(KEY_ALT, true)
		_key(g[1], true)
		var seen := PackedFloat32Array()
		for i in 60:
			await tree.physics_frame
			var d: Vector3 = player.call("head_world_position") - at
			seen.append(Vector2(d.x, d.z).length())
		var full := seen[seen.size() - 1]
		m[g[0] + "_m"] = full
		for i in seen.size():
			if seen[i] >= full * 0.9:
				m[g[0] + "_s"] = (i + 1) * DT
				break

func _camera_feel(m: Dictionary) -> void:
	# The mouse: the view has turned when look() returns (no smoothing).
	await _place(Vector3(0, 0.01, 200))
	var yaw := player.rotation.y
	player.call("look", Vector2(100, 0))
	m["mouse_100_counts_deg"] = rad_to_deg(absf(angle_difference(yaw, player.rotation.y)))
	# Camera bobs against footstep sounds while walking.
	await _place(Vector3(0, 0.01, 200))
	_key(KEY_W, true)
	await _ticks(60)
	var steps := 0
	var bobs := 0
	var last_p: float = player.step_progress()
	var a := _head_y()
	var b := a
	var at_foot := 0.0
	var mean := 0.0
	for i in 600:
		await tree.physics_frame
		var p: float = player.step_progress()
		var y := _head_y()
		if p < last_p:
			steps += 1
			at_foot += y
		last_p = p
		if b < a and b <= y:
			bobs += 1
		a = b
		b = y
		mean += y
	m["bobs_per_step"] = float(bobs) / maxi(steps, 1)
	# How far below the middle of the bob the head is when the foot is heard (positive = low, in step).
	m["bob_low_at_step_m"] = mean / 600.0 - at_foot / maxi(steps, 1)
	# Landing dip: a 2 m drop.
	await _place(Vector3(-70, 2.01, 0))
	player.global_position = Vector3(-67, 2.0, 0)
	var dip := 0.0
	var eye := float((player.get("_cfg") as Dictionary)["eyeHeight"])
	for i in 90:
		await tree.physics_frame
		dip = maxf(dip, eye - _head_y())
	m["land_dip_2m_m"] = dip
	# Field of view push while sprinting.
	await _place(Vector3(0, 0.01, 250), 60)
	var cam: Camera3D = player.get("_camera")
	var f := cam.fov
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _ticks(90)
	m["sprint_fov_deg"] = cam.fov - f
	_release()
