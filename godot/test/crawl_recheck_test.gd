# Lying and crawling (#1243) after main moved on underneath it (new stair, ledge and wall-rub code, HUD for all watchers):
# getting up under a slab, kerbs, narrow ledges and walls while lying, the noise per floor, and the two bars against what each
# guard and dog decides for a lying man.
#   godot --headless --path godot -s res://test/crawl_recheck_test.gd --fixed-fps 60
# Prints "CRAWL RECHECK OK" (exit 0) or "CRAWL RECHECK FAIL: <reasons>" (exit 1), and the numbers.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")
const PlayerScene := preload("res://scenes/player.tscn")

const LEDGE_H := 0.25   # as narrow_ledge_test.gd builds its foundation
const WALL_Z := -5.0

var _root: Node3D
var _player: CharacterBody3D
var _p: Dictionary
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://settings.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("  FAIL: ", why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _tap(code: Key) -> void:
	_key(code, true)
	await _ticks(3)
	_key(code, false)
	await _ticks(30)

func _box(size: Vector3, at: Vector3, tag := "") -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	if tag != "":
		body.set_meta("surface", tag)
	_root.add_child(body)
	return body

# A fresh floor and a fresh player, lying at `at` if asked (put down in the open first, then moved).
func _world(lying: bool, at := Vector3(0, 0.01, 0), tag := "") -> void:
	for k in [KEY_W, KEY_CTRL, KEY_SPACE]:
		_key(k, false)
	if _root != null:
		_root.free()
	_root = Node3D.new()
	root.add_child(_root)
	current_scene = _root
	_box(Vector3(300, 1, 300), Vector3(0, -0.5, 0), tag)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.01, 100)
	await _ticks(20)
	if lying:
		await _tap(KEY_Z)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	(_player.get("_flashlight") as Node3D).visible = false  # your own torch would light you fully in every case

func _prone() -> bool:
	return bool(_player.stealth_state()["prone"])

func _crouched() -> bool:
	return bool(_player.stealth_state()["crouched"])

func _tall() -> float:
	return ((_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).height

func _state() -> String:
	return "lying" if _prone() else ("crouched" if _crouched() else "standing")

# ---- 1a: getting up under a slab that is no car ------------------------------------------------------------------------

func _under_slab(under: float) -> void:
	await _world(false)
	_box(Vector3(3, 0.2, 3), Vector3(0, under + 0.1, -4))
	_player.global_position = Vector3(0, 0.01, -1.5)
	await _ticks(20)
	await _tap(KEY_Z)
	_key(KEY_W, true)
	for i in 600:
		await physics_frame
		if _player.global_position.z <= -4.0:
			break
	_key(KEY_W, false)
	await _ticks(20)
	_check(_prone() and absf(_player.global_position.z + 4.0) < 0.2, "slab %.2f: not lying under its middle (z %.2f)" % [under, _player.global_position.z])

func _slabs() -> void:
	for under: float in [0.4, 1.2]:
		for key: Array in [[KEY_Z, "Z"], [KEY_C, "C"], [KEY_SPACE, "Space"], [KEY_CTRL, "Ctrl held"]]:
			await _under_slab(under)
			var y := _player.global_position.y
			var top := y
			var held := ""
			_key(key[0], true)
			for i in 30:
				await physics_frame
				top = maxf(top, _player.global_position.y)
			held = _state()
			_key(key[0], false)
			for i in 60:
				await physics_frame
				top = maxf(top, _player.global_position.y)
			var after := _state()
			print("1a slab underside %.2f m, %-9s: while pressed %s, after %s, capsule %.2f, eye %.2f, feet rose %.3f" % [under, key[1],
				held, after, _tall(), (_player.get_node("Head") as Node3D).position.y, top - y])
			var want := "lying"
			if under > 1.0 and key[1] != "Space":
				want = "crouched"
			_check(after == want, "slab %.2f, %s: %s, want %s" % [under, key[1], after, want])
			_check(top - y < 0.02, "slab %.2f, %s: feet rose %.3f m" % [under, key[1], top - y])

# ---- 1b: a threshold or kerb across the way (numbers to know) -----------------------------------------------------------

func _kerbs() -> void:
	for deep: float in [0.1, 1.0]:
		for h: float in [0.05, 0.1, 0.2, 0.3, 0.45]:
			var row := []
			for way: String in ["lying", "crouched"]:
				await _world(way == "lying")
				_box(Vector3(20, h, deep), Vector3(0, h * 0.5, -1.5 - deep * 0.5))
				if way == "crouched":
					_player.global_position = Vector3(0, 0.01, 0)
					await _tap(KEY_C)
				var top := 0.0
				var low := 0.0
				var drops := 0   # a fall back of over 2 cm in one tick while still on the thing: a hop
				var last := _player.global_position
				_key(KEY_W, true)
				for i in int((3.0 + deep) / float(_p["proneSpeed" if way == "lying" else "crouchSpeed"]) * 60.0 * 1.3):
					await physics_frame
					var at := _player.global_position
					top = maxf(top, at.y)
					low = minf(low, at.y)
					if last.y - at.y > 0.02 and at.z > -1.5 - deep + 0.1:
						drops += 1
					last = at
				_key(KEY_W, false)
				var passed := _player.global_position.z < -1.5 - deep - 0.3
				row.append("%-8s %s (ended z %.2f, feet max %.3f, min %.3f, drops %d, still %s)" % [way, "over" if passed else "STOPS",
					_player.global_position.z, top, low, drops, _state()])
				_check(low > -0.02, "kerb %.2f, %s: fell through (%.3f)" % [h, way, low])
				_check(way != "lying" or _prone(), "kerb %.2f: got up by itself" % h)
			print("1b kerb %.2f m high, %.1f deep: %s | %s" % [h, deep, row[0], row[1]])

# ---- 1c: narrow ledges (#1314) --------------------------------------------------------------------------------------

# Crawl for `seconds` at `deg` between the walking line and the wall. Returns [m along, lowest feet, highest feet, up-down m].
func _crawl(deg: float, seconds: float) -> Array:
	_player.rotation.y = -deg_to_rad(90.0 - deg)
	await _ticks(10)
	var from := _player.global_position.x
	var low := _player.global_position.y
	var high := low
	var travel := 0.0
	var last := low
	_key(KEY_W, true)
	for i in int(seconds * 60.0):
		await physics_frame
		var y := _player.global_position.y
		low = minf(low, y)
		high = maxf(high, y)
		travel += absf(y - last)
		last = y
	_key(KEY_W, false)
	await _ticks(10)
	return [_player.global_position.x - from, low, high, travel]

func _ledges() -> void:
	# Beside a ledge too narrow to stand on, rubbing along it.
	for deep: float in [0.03, 0.09, 0.2, 0.3]:
		for deg: float in [20.0, 45.0, 75.0]:
			await _world(true, Vector3(-10, 0.01, WALL_Z + deep + 0.4))
			_box(Vector3(80, 2.5, 1), Vector3(0, 1.25, WALL_Z - 0.5))
			_box(Vector3(80, LEDGE_H, deep), Vector3(0, LEDGE_H * 0.5, WALL_Z + deep * 0.5))
			var got := await _crawl(deg, 8.0)
			var want := float(_p["proneSpeed"]) * cos(deg_to_rad(deg)) * 8.0
			print("1c beside ledge %.2f deep, %2d deg: %.2f m along (free %.2f), feet %.3f..%.3f, up-down %.3f, %s" % [deep, deg, got[0], want, got[1], got[2], got[3], _state()])
			_check(got[0] > want * 0.5, "ledge %.2f, %d deg: stuck, %.2f m along" % [deep, deg, got[0]])
			_check(got[1] > -0.02 and got[2] < 0.02 and got[3] < 0.05, "ledge %.2f, %d deg: feet %.3f..%.3f, up-down %.3f" % [deep, deg, got[1], got[2], got[3]])
	# Lying on top of one and crawling along it.
	for deep: float in [0.2, 0.3, 0.45]:
		for deg: float in [0.0, 10.0, 30.0]:
			await _world(true, Vector3(-10, LEDGE_H + 0.01, WALL_Z + minf(deep * 0.5, 0.18)))
			_box(Vector3(80, 2.5, 1), Vector3(0, 1.25, WALL_Z - 0.5))
			_box(Vector3(80, LEDGE_H, deep), Vector3(0, LEDGE_H * 0.5, WALL_Z + deep * 0.5))
			var got := await _crawl(deg, 8.0)
			var want := float(_p["proneSpeed"]) * cos(deg_to_rad(deg)) * 8.0
			print("1c on ledge %.2f deep, %2d deg into the wall: %.2f m along (free %.2f), feet %.3f..%.3f, up-down %.3f, %s" % [deep, deg, got[0], want, got[1], got[2], got[3], _state()])
			_check(got[0] > want * 0.5, "on ledge %.2f, %d deg: stuck, %.2f m along" % [deep, deg, got[0]])
			_check(got[1] > LEDGE_H - 0.02 and got[2] < LEDGE_H + 0.02 and got[3] < 0.05, "on ledge %.2f, %d deg: feet %.3f..%.3f, up-down %.3f" % [deep, deg, got[1], got[2], got[3]])

# ---- 1d: along a wall at a slant (#1289) ----------------------------------------------------------------------------

func _walls() -> void:
	for deg: float in [20.0, 45.0, 60.0, 80.0]:
		await _world(true, Vector3(-10, 0.01, WALL_Z + 0.3))
		_box(Vector3(80, 3, 1), Vector3(0, 1.5, WALL_Z - 0.5))
		var got := await _crawl(deg, 12.0)
		var speed: float = got[0] / 12.0
		print("1d wall, %2d deg into it: %.3f m/s along (free %.3f), feet %.3f..%.3f, gap to wall %.2f" % [deg, speed,
			float(_p["proneSpeed"]) * cos(deg_to_rad(deg)), got[1], got[2], _player.global_position.z - WALL_Z])
		_check(speed > 0.0 and speed > 0.5 * float(_p["proneSpeed"]) * cos(deg_to_rad(deg)), "wall %d deg: %.3f m/s along" % [deg, speed])
		_check(got[1] > -0.02 and got[2] < 0.02, "wall %d deg: feet %.3f..%.3f" % [deg, got[1], got[2]])

# ---- 2: noise by floor ----------------------------------------------------------------------------------------------

func _floors() -> void:
	var want := {"concrete": 0.05, "gravel": 0.0625, "metal": 0.07, "grass": 0.035}
	for tag: String in want:
		await _world(true, Vector3(0, 0.01, 0), tag)
		_key(KEY_W, true)
		await _ticks(90)
		var moving: float = _player.stealth_noise
		var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
		var surface: String = _player.stealth.surface
		_key(KEY_W, false)
		await _ticks(60)
		var still: float = _player.stealth_noise
		print("2 %-8s (seen as %s): crawling at %.2f m/s noise %.4f (want %.4f), lying still %.4f" % [tag, surface, speed, moving, want[tag], still])
		_check(surface == tag, "floor %s read as %s" % [tag, surface])
		_check(absf(moving - float(want[tag])) <= float(want[tag]) * 0.1, "%s: noise %.4f, want %.4f" % [tag, moving, want[tag]])
		_check(still == 0.0, "%s: lying still makes %.4f" % [tag, still])

# ---- 3: the bars against each guard's own decision ------------------------------------------------------------------

var _brains: Array[GuardBrain] = []
var _dogs: Array[DogBrain] = []

# A guard `at` metres off the player, turned `yaw` away from facing him, with a dog beside him. Stepped by hand.
func _guard(at: Vector3, yaw: float, torch: bool) -> void:
	var cfg := GameData.load_data("depot6/guards")
	var guard := GuardPatrol.create({"id": "T%d" % _brains.size(), "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0,
		"route": [{"x": 0, "z": -200, "pause_s": 1000.0, "look_yaw": 0}]}, cfg["tuning"], true)
	_root.add_child(guard)
	guard.drive_enabled = false
	guard.set_physics_process(false)
	var brain := GuardBrain.attach(guard)
	brain.set_physics_process(false)
	brain.age = 100.0
	brain._sway_t = 0.0
	var dog := DogBrain.attach(guard)
	dog.set_physics_process(false)
	dog.age = 100.0
	guard.global_position = Vector3(_player.global_position.x + at.x, 0.0, _player.global_position.z + at.z)
	guard.rotation.y = atan2(at.x, at.z) + yaw
	guard.model.set_torch(torch)
	dog.global_position = guard.global_position + Vector3(0.4, 0.0, 0.2)
	_brains.append(brain)
	_dogs.append(dog)

func _wipe() -> void:
	var eye: Node = _player.get_node("StealthEye")
	for m: StringName in eye.get_meta_list():
		eye.remove_meta(m)
	eye.call("set_tick", {})
	var bar: Node = _player.get_node("NoiseBar")
	(bar.get("_dogs") as Dictionary).clear()
	bar.call("_pick_dog")

func _hud() -> Dictionary:
	var noise_bar: Node = _player.get_node("NoiseBar")
	var vis_bar: Node = _player.get_node("VisibilityBar")
	var eye: Node = _player.get_node("StealthEye")
	noise_bar.call("_process", 0.001)
	vis_bar.call("_process", 0.001)
	return {"noise_level": int(noise_bar.get("level")), "noise_tick": float(noise_bar.get("guard_tick")), "dog_tick": float(noise_bar.get("dog_tick")),
		"noise_red": bool(noise_bar.call("over_a_tick")), "vis_level": int(vis_bar.get("level")), "vis_tick": float(vis_bar.get("guard_tick")),
		"vis_red": bool(vis_bar.call("over_the_tick")), "eye": bool(eye.call("seeing")), "flash": bool(eye.call("hearing_over"))}

# rows: [metres from him along x, along z, yaw off him, torch]. `keys_w`: crawling while they sense.
func _scene(name_: String, rows: Array, lamp: float, crawling: bool, tag := "") -> void:
	await _world(true, Vector3(0, 0.01, 0), tag)
	if lamp > 0.0:
		var l := OmniLight3D.new()
		l.light_energy = lamp
		l.omni_range = 8.0
		l.position = Vector3(0.5, 3.0, 0.5)
		_root.add_child(l)
	_brains.clear()
	_dogs.clear()
	_key(KEY_W, crawling)
	await _ticks(30)
	# Freeze him mid-crawl (velocity kept, so his noise stays): a guard put into the world must not shove him.
	_player.set_physics_process(false)
	for row: Array in rows:
		_guard(Vector3(row[0], 0, row[1]), row[2], row[3])
	await _ticks(30)
	var st: Node = _player.stealth
	_check(absf(_player.global_position.x) < 0.05 and _player.global_position.z > -0.6, "%s: he moved off his spot %s" % [name_, _player.global_position])
	print("3 %s: lying (stance %s, prone %s, move %s), noise %.4f, visibility %.4f, light %.3f" % [name_, st.stance, st.prone, st.move, st.noise, st.visibility, st.light])
	_check(st.prone, name_ + ": not lying")
	var l_cfg: Dictionary = GameData.load_data("stealth")["LIGHT"]
	var as_prone := Sense.visibility(st.light, "prone", 0.1 if crawling else 0.0, {})
	var as_crouch := Sense.visibility(st.light, "crouch", 0.1 if crawling else 0.0, {})
	print("    visibility for this light: lying %.4f (x%.2f), crouched it would be %.4f (x%.2f)" % [as_prone, l_cfg["prone"], as_crouch, l_cfg["crouch"]])
	_check(absf(st.visibility - as_prone) < 0.001, "%s: visibility %.4f is not the lying one %.4f" % [name_, st.visibility, as_prone])
	var any_hears := false
	var any_sees := false
	for i in _brains.size():
		var r: Dictionary = _brains[i]._perceive_player(_player)
		var hears := float(r["hear"]) >= 1.0
		var sees := float(r["sight"]) >= 1.0
		any_hears = any_hears or hears
		any_sees = any_sees or sees
		_wipe()
		_brains[i]._sense(0.1, [_player])
		var h := _hud()
		var inp: Dictionary = r["inputs"]
		print("    guard %d at %4.1f m: HAŁAS %3d tick %6.1f %-4s | he hears %-5s || WIDOCZNOŚĆ %3d tick %5.1f %-4s eye %-4s | he sees %-5s (his vis %.4f, beam %.4f, sight %.2f, cover %.2f)" % [
			i, r["dist"], h["noise_level"], h["noise_tick"], "red" if h["noise_red"] else "calm", hears, h["vis_level"], h["vis_tick"],
			"red" if h["vis_red"] else "calm", "red" if h["eye"] else "calm", sees, inp["vis"], inp["beam"], r["sight"], inp["cover"]])
		var who := "%s, guard %d" % [name_, i]
		_check(h["noise_level"] == Sense.level(st.noise) and h["vis_level"] == Sense.level(st.visibility), who + ": bar level is not the player's number")
		_check(is_equal_approx(inp["vis"], st.visibility) and is_equal_approx(inp["noise"], st.noise), who + ": he uses other numbers than the bars")
		_check(h["noise_red"] == hears and h["flash"] == hears, who + ": HAŁAS red %s, hears %s" % [h["noise_red"], hears])
		_check(h["vis_red"] == sees and h["eye"] == sees, who + ": WIDOCZNOŚĆ red %s eye %s, sees %s" % [h["vis_red"], h["eye"], sees])
		if h["vis_tick"] > 0.0:
			_check((float(st.visibility) * 100.0 >= h["vis_tick"]) == sees or h["vis_level"] <= 1, who + ": tick and decision differ")
	_wipe()
	var dog_hears := false
	for i in _brains.size():
		var d: Dictionary = _dogs[i].perceive(_player)
		dog_hears = dog_hears or bool(d["hear"])
		_wipe()
		_dogs[i]._sense(0.2, [_player])
		var h := _hud()
		print("    dog   %d at %4.1f m: dog tick %6.1f, HAŁAS %s | it hears %s (needs %.1f)" % [i, d["dist"], h["dog_tick"], "red" if h["noise_red"] else "calm", d["hear"], d["need"]])
		_check(h["noise_red"] == bool(d["hear"]), "%s, dog %d: HAŁAS red %s, hears %s" % [name_, i, h["noise_red"], d["hear"]])
	_wipe()
	for i in _brains.size():
		_brains[i]._sense(0.1, [_player])
		_dogs[i]._sense(0.2, [_player])
	var all := _hud()
	print("    all of them: HAŁAS %s (somebody hears %s), WIDOCZNOŚĆ %s eye %s (somebody sees %s)" % ["red" if all["noise_red"] else "calm",
		any_hears or dog_hears, "red" if all["vis_red"] else "calm", "red" if all["eye"] else "calm", any_sees])
	_check(all["noise_red"] == (any_hears or dog_hears), name_ + ": all together, HAŁAS")
	_check(all["vis_red"] == any_sees and all["eye"] == any_sees, name_ + ": all together, WIDOCZNOŚĆ")
	_key(KEY_W, false)

func _bars() -> void:
	var three := [[1.0, 0.0, 0.0, false], [0.0, -8.0, 0.0, false], [-14.0, 0.0, 0.6, false]]
	await _scene("dark, crawling", three, 0.0, true)
	await _scene("dark, still", three, 0.0, false)
	await _scene("lamp, crawling", three, 2.0, true)
	await _scene("lamp, still", three, 2.0, false)
	await _scene("lamp, crawling on metal", [[1.5, 0.0, 0.0, false], [0.0, -10.0, 0.0, false], [-18.0, 0.0, 0.0, false]], 2.0, true, "metal")
	await _scene("dark, a torch on him, crawling", [[0.0, -7.0, 0.0, true], [12.0, 0.0, 0.0, false]], 0.0, true)
	await _scene("dark, a torch on him, still", [[0.0, -14.0, 0.0, true], [-6.0, 0.0, 2.5, false]], 0.0, false)

# Known limit, printed only: guards (and the lamp measurement) aim at a point 0.65 m up for a lying man as for a crouched one,
# while the lying body ends 0.30 m up. The bars agree with the guard; the guard sees over cover that hides the whole body.
func _low_wall() -> void:
	await _world(true)
	var l := OmniLight3D.new()
	l.light_energy = 3.0
	l.omni_range = 8.0
	l.position = Vector3(0.5, 3.0, 0.5)
	_root.add_child(l)
	_box(Vector3(6, 0.5, 0.2), Vector3(0, 0.25, -0.5))
	_brains.clear()
	_dogs.clear()
	await _ticks(30)
	_player.set_physics_process(false)
	_guard(Vector3(0, 0, -7), 0.0, false)
	await _ticks(30)
	var r: Dictionary = _brains[0]._perceive_player(_player)
	var eyes: Vector3 = _brains[0].guard.eye_position()
	var rays := []
	for h: float in [0.15, 0.22, 0.3, 0.65]:
		var q := PhysicsRayQueryParameters3D.create(eyes, _player.global_position + Vector3.UP * h, 1, [_player.get_rid(), _brains[0].guard.get_rid()])
		rays.append("%.2f m %s" % [h, "clear" if root.world_3d.direct_space_state.intersect_ray(q).is_empty() else "hidden"])
	print("FINDING (not checked): lying behind a 0.50 m wall, guard 7 m: %s; he counts cover %.2f, sight margin %.2f, sees %s" % [", ".join(rays),
		r["inputs"]["cover"], r["sight"], float(r["sight"]) >= 1.0])

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	_p = GameData.load_data("player")["PLAYER"]
	var only := OS.get_cmdline_user_args()
	for part: Array in [["slabs", _slabs], ["kerbs", _kerbs], ["ledges", _ledges], ["walls", _walls], ["floors", _floors], ["bars", _bars], ["lowwall", _low_wall]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("CRAWL RECHECK OK")
		quit(0)
	else:
		print("CRAWL RECHECK FAIL: %s" % "; ".join(_fails))
		quit(1)
