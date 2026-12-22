# Headless test of fall damage (#762): player_health.gd, its hooks in player.gd, the save and the room.
#   godot --headless --path godot --fixed-fps 60 -s res://test/fall_health_test.gd
# Prints "FALL HEALTH OK" (exit 0) or "FALL HEALTH FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetStateScript := preload("res://scripts/net_state.gd")
const PlayerScene := preload("res://scenes/player.tscn")

var _root: Node3D
var _player: CharacterBody3D
var _gs: Node
var _health: Node
var _cfg: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))          # floor, top at y = 0
	for i in 12:                                             # stairs: 3.6 m high, going down towards -Z
		var h := 0.3 * (12 - i)
		_box(Vector3(30, h * 0.5, -i * 0.4), Vector3(3, h, 0.4))
	_box(Vector3(30, 1.8, 2.2), Vector3(3, 3.6, 4))          # their landing at the top
	_box(Vector3(60, 0.9, 0), Vector3(4, 1.8, 8))            # a 1.8 m ledge and a 2.6 m one: front edges at z = -4
	_box(Vector3(80, 1.3, 0), Vector3(4, 2.6, 8))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_run()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _place(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	await _ticks(90)

# A fresh body dropped from `m` metres above the floor: the leg HP it cost.
func _drop(m: float) -> float:
	await _place(Vector3(0, 0, 0))
	_gs.state["health"] = {}
	await _place(Vector3(0, m, 0))
	return _health.max_hp("legs") - _health.hp("legs")

# Run forward off the front edge of a ledge `h` m high at x, jumping just before the edge or not: the leg HP it cost.
func _off_ledge(x: float, h: float, jump: bool) -> float:
	await _place(Vector3(x, h, 0))
	_gs.state["health"] = {}
	var top := h
	var jumped := false
	_key(KEY_W, true)
	for i in 150:
		await physics_frame
		if jump and not jumped and _player.global_position.z < -3.6:
			jumped = true
			_key(KEY_SPACE, true)
		top = maxf(top, _player.global_position.y)
		if _player.global_position.z < -4.5 and _player.is_on_floor():
			break
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	await _ticks(30)
	var lost: float = _health.max_hp("legs") - _health.hp("legs")
	print("ledge %.1f m, jump %s: highest %.2f m, landed y=%.2f, legs -%.0f" % [h, jump, top, _player.global_position.y, lost])
	if _player.global_position.y > 0.05 or (jump and top < h + 0.5):
		return -1.0
	return lost

# Speed a quarter of a second into a slide out of a sprint; 0 = the slide did not start.
func _slide_speed() -> float:
	await _place(Vector3(-20, 0, 60))
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _ticks(30)
	_key(KEY_C, true)
	await _ticks(15)
	var v := 0.0
	if _player.stealth_state()["slide"]:
		v = Vector2(_player.velocity.x, _player.velocity.z).length()
	for k in [KEY_C, KEY_W, KEY_SHIFT]:
		_key(k, false)
	await _ticks(90)
	_player.set("_crouch_toggle", false)
	_player.set("_stamina", 1.0)
	return v

# Metres per second on flat ground with W (and Shift) held.
func _speed(run: bool) -> float:
	await _place(Vector3(-20, 0, 40))
	_key(KEY_SHIFT, run)
	_key(KEY_W, true)
	await _ticks(30)
	var from := _player.global_position
	await _ticks(60)
	var v := _player.global_position.distance_to(from)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	return v

func _fail(reason: String) -> void:
	print("FALL HEALTH FAIL: %s" % reason)
	quit(1)

func _run() -> void:
	await _ticks(10)
	_gs = root.get_node("GameState")
	_health = _player.get_node("Health")
	_cfg = GameData.load_data("health")
	var dmg := float(_cfg["FALL"]["damage"])
	var extra := float(_cfg["FALL"]["damagePerExtraM"])
	var slow := float(_cfg["LEGS"]["slowPerLevel"])

	# 1. Heights: under the limit nothing, over it the data's damage, more from higher up.
	for c: Array in [[2.0, 0.0, 0], [2.4, 0.0, 0], [2.6, dmg, 1], [4.1, dmg + extra, 1], [5.6, minf(dmg + 3 * extra, 60.0), 2]]:
		var lost: float = await _drop(c[0])
		print("drop %.1f m: legs -%.0f HP (%.0f left), level %d, speed x%.2f" % [c[0], lost, _health.hp("legs"), _health.level("legs"), _health.speed_factor()])
		if not is_equal_approx(lost, c[1]) or _health.level("legs") != c[2]:
			return _fail("drop %.1f m: lost %.0f level %d, want %.0f level %d" % [c[0], lost, _health.level("legs"), c[1], c[2]])

	# 1b. The height is from the ground you left: the jump's own 0.7 m does not count.
	for c: Array in [[60.0, 1.8, 0.0], [80.0, 2.6, dmg]]:
		for jump in [false, true]:
			var lost: float = await _off_ledge(c[0], c[1], jump)
			if not is_equal_approx(lost, c[2]):
				return _fail("off a %.1f m ledge (jump %s): lost %.0f, want %.0f" % [c[1], jump, lost, c[2]])

	# 1c. The slide is slowed like walking; bad legs do not slide.
	_gs.state["health"] = {}
	var whole: float = await _slide_speed()
	_gs.state["health"] = {"legs": 40.0}
	var sore: float = await _slide_speed()
	_gs.state["health"] = {"legs": 10.0}
	var none: float = await _slide_speed()
	print("slide: healthy %.3f m/s, hurt %.3f m/s, bad %.3f (0 = no slide)" % [whole, sore, none])
	if whole < 3.0 or absf(sore / whole - (1.0 - slow)) > 0.02 or none != 0.0:
		return _fail("slide speeds")

	# 2. Walking and running speed, healthy / hurt / bad.
	for run in [false, true]:
		_gs.state["health"] = {}
		var base: float = await _speed(run)
		for lv: Array in [[40.0, 1], [10.0, 2]]:
			_gs.state["health"] = {"legs": lv[0]}
			var v: float = await _speed(run)
			print("%s: healthy %.3f m/s, level %d %.3f m/s" % ["run" if run else "walk", base, lv[1], v])
			var want: float = 1.0 - slow * lv[1]
			if run and lv[1] == 2:
				var pl: Dictionary = GameData.load_data("player")["PLAYER"]
				want *= float(pl["walkSpeed"]) / float(pl["runSpeed"])   # bad legs do not sprint (#763): Shift gives the walking speed
			if absf(v / base - want) > 0.02:
				return _fail("speed ratio %.3f at level %d" % [v / base, lv[1]])

	# 3. Sprinting down 3.6 m of stairs is not a fall, and neither is being moved from high up to the ground.
	_gs.state["health"] = {}
	await _place(Vector3(30, 3.6, 2.0))
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _ticks(100)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	await _ticks(30)
	var end := _player.global_position
	print("stairs: ended at y=%.2f z=%.2f, legs %.0f" % [end.y, end.z, _health.hp("legs")])
	if end.y > 0.05 or _health.hp("legs") < _health.max_hp("legs"):
		return _fail("running down stairs hurt, or did not get down")
	_player.global_position = Vector3(0, 8, 60)
	await _ticks(5)   # in the air
	await _place(Vector3(0, 0.02, 60))
	if _health.hp("legs") < _health.max_hp("legs"):
		return _fail("being moved down counted as a fall (legs %.0f)" % _health.hp("legs"))

	# 4. What a zone cannot take goes to the other one; both at 0 stays there.
	for c: Array in [[4.1, dmg + extra], [5.6, dmg + 3 * extra]]:
		_gs.state["health"] = {"legs": 20.0}
		_health.fell(c[0])
		print("%.1f m (%.0f HP) with legs at 20: legs %.0f, arms %.0f" % [c[0], c[1], _health.hp("legs"), _health.hp("arms")])
		if _health.hp("legs") != 0.0 or _health.hp("arms") != maxf(0.0, _health.max_hp("arms") - (c[1] - 20.0)):
			return _fail("overflow")
	_gs.state["health"] = {"legs": 0.0}
	_health.fell(2.6)
	if _health.hp("arms") != _health.max_hp("arms") - dmg or _health.hp("legs") != 0.0:
		return _fail("legs at 0: arms %.0f legs %.0f" % [_health.hp("arms"), _health.hp("legs")])
	_health.fell(9.0)
	_health.fell(9.0)
	if _health.hp("arms") != 0.0 or _health.hp("legs") != 0.0:
		return _fail("both should stay at 0")

	# 5. Save and load (the injury saves by itself), a new game heals.
	_gs.state["health"] = {}
	_health.fell(2.6)
	_gs.reset_state()
	if _health.hp("legs") != _health.max_hp("legs"):
		return _fail("a new game did not heal")
	if not _gs.load_game() or _health.hp("legs") != _health.max_hp("legs") - dmg:
		return _fail("after load legs %.0f" % _health.hp("legs"))
	print("save + load: legs %.0f" % _health.hp("legs"))

	# 6. A room: the guest keeps his own wounds, not the host's (without a network: the welcome and the leaving).
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar is_host := false\nvar online := false\n"
	stub.reload()
	var net: Node = stub.new()
	var guest: Node = (load("res://scripts/save_state.gd") as GDScript).new()
	var sync: Node = NetStateScript.new()
	sync._net = net
	sync.gs = guest
	guest.state["health"] = {"legs": 40.0}
	var host_state: Dictionary = guest.state.duplicate(true)
	host_state["health"] = {"legs": 5.0}
	sync._welcome(host_state)
	if guest.state["health"] != {"legs": 40.0}:
		return _fail("guest took the host's wounds: %s" % str(guest.state["health"]))
	if sync._view(guest.state).has("health") or not sync.clean_ops([[["health", "legs"], "a", -10]]).is_empty():
		return _fail("health is shared through ops")
	guest.state["health"] = {"legs": 20.0}   # hurt while a guest
	sync._welcome(host_state)                # the host started over
	if guest.state["health"] != {"legs": 20.0}:
		return _fail("a second welcome changed the guest's wounds")
	sync._on_left()
	if guest.state["health"] != {"legs": 20.0} or guest.net_guest:
		return _fail("after leaving: %s" % str(guest.state["health"]))
	print("guest: own legs 40 at joining (host 5), 20 after leaving")
	for n in [net, guest, sync]:
		n.free()

	DirAccess.remove_absolute("user://save.json")
	print("FALL HEALTH OK")
	quit(0)
