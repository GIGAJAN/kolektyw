# Headless test: guards and the dog hear a step by the floor under it (#1254), the same recognition as the step sound.
#   godot --headless --path godot -s res://test/step_noise_surface_test.gd --fixed-fps 60
# Prints "STEP NOISE SURFACE OK" (exit 0) or "STEP NOISE SURFACE FAIL: <reason>" (exit 1), and the distances.
#  1. one untagged slab, the floor named only by a "surface_map" node (as depot 6's yard): the same walk is louder on gravel
#     than on concrete, and quieter on dirt and grass;
#  2. the real guard's and dog's hearing (their brains and data) carry it that much farther or shorter;
#  3. a tagged floor body wins over the map;
#  4. a run on a loud floor (gravel, metal, glass) carries past a run on concrete; quiet floors, a full bag, hurt legs,
#     a landing or a bump never pass a concrete run;
#  5. the HUD says so: with the real guard and dog brains, a run heard from past 30 m (a threshold above 100) puts the tick
#     at the bar's full end, turns the bar red and meets the eye's flash condition; on concrete there, no tick.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const FLOORS := ["gravel", "concrete", "dirt", "grass", "metal", "glass"]
# Metres a guard / the dog hears (guard 30 m and dog 35 m for a run on concrete, suchar).
const GUARD_WALK := {"concrete": 15.0, "gravel": 18.75, "dirt": 12.0, "grass": 10.5, "metal": 21.0, "glass": 25.5}
const GUARD_RUN := {"concrete": 30.0, "gravel": 37.5, "dirt": 24.0, "grass": 21.0, "metal": 42.0, "glass": 45.0}
const DOG_RUN := {"concrete": 35.0, "gravel": 43.75, "dirt": 28.0, "grass": 24.5, "metal": 49.0, "glass": 52.5}
const LANE := Vector3(40, 0.05, 0)        # where he walks on the untagged slab
const TAGGED := Vector3(-40, 0.05, 0)     # the tagged slab

class FakeMap extends Node:
	var floor_name := "concrete"
	func surface_at(_p: Vector3) -> String:
		return floor_name

class EyeSrc extends Node:   # a crouched man as loud as asked (the eye only works while crouched)
	var stance := "crouch"
	var noise := 0.0
	var visibility := 0.05
	var beam := 0.0
	var torch_on := false

class Heard extends Node3D:   # stands where we ask, as loud as the real player was
	var stealth_noise := 0.0

var _root: Node3D
var _player: CharacterBody3D
var _map: FakeMap
var _brain: GuardBrain
var _dog: DogBrain

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	create_timer(90.0).timeout.connect(_fail.bind("timed out"))
	_run.call_deferred()

func _fail(reason: String) -> void:
	print("STEP NOISE SURFACE FAIL: %s" % reason)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _slab(at: Vector3, size: Vector3, tag := "") -> void:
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

# A new guard and dog standing at `at`, brains stepped by hand: no memory of the case before.
func _new_guard(at: Vector3) -> GuardPatrol:
	var cfg := GameData.load_data("depot6/guards")
	var guard := GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0,
		"route": [{"x": at.x, "z": at.z, "pause_s": 1000.0, "look_yaw": 0}]}, cfg["tuning"], true)
	_root.add_child(guard)
	guard.drive_enabled = false
	guard.set_physics_process(false)
	_brain = GuardBrain.attach(guard)
	_brain.set_physics_process(false)
	_brain.age = 100.0   # past arrivalGrace: he notices from the start
	_dog = DogBrain.attach(guard)
	_dog.set_physics_process(false)
	return guard

# The real player runs on `floor_name` and the guard (or only the dog) is `metres` to his side. Returns what the HUD says.
func _hud(floor_name: String, metres: float, dog := false) -> Dictionary:
	var eye: Node = _player.get_node("StealthEye")
	var bar: Node = _player.get_node("NoiseBar")
	eye.call("set_tick", {})
	eye.remove_meta("tick_claim")
	bar.call("clear_dog", _dog.get_instance_id())
	(_dog.get_parent() as Node).free()
	_map.floor_name = floor_name
	_player.global_position = LANE
	_player.velocity = Vector3.ZERO
	_player.set("_stamina", 1.0)
	await _ticks(30)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _ticks(45)
	var guard := _new_guard(Vector3(_player.global_position.x - metres, 0.0, _player.global_position.z))
	await _ticks(2)
	for i in 10:
		guard.global_position = Vector3(_player.global_position.x - metres, 0.0, _player.global_position.z)
		if dog:   # what its sniff does for a sneaking player's bar (a runner is not asked, only its figures matter here)
			_dog._feed_bar(bar, _dog.perceive(_player, true), true)
		else:
			_brain.tick(1.0 / 60.0, [_player])
		await _ticks(1)
	var out := {"tick": float(bar.get("dog_tick" if dog else "guard_tick")), "red": bool(bar.call("over_a_tick")),
		"eye": bool(eye.call("hearing_over")), "fill": float(bar.call("fill_fraction")), "noise": float(_player.stealth_noise)}
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("HUD %s %-8s at %2.0f m: noise %.2f, tick %.1f, bar full %.2f, red %s, eye %s" %
		["dog  " if dog else "guard", floor_name, metres, out["noise"], out["tick"], out["fill"], out["red"], out["eye"]])
	return out

# [floor, metres, tick expected (-1 = none), heard]
func _check_hud(rows: Array, dog: bool) -> bool:
	for row: Array in rows:
		var r := await _hud(row[0], row[1], dog)
		var heard: bool = row[3]
		var slack := 3.0 if dog else 1.0   # the dog stands at heel, not exactly on the guard's spot
		var ok := absf(float(r["tick"]) - float(row[2])) < slack and bool(r["red"]) == heard and float(r["fill"]) > 0.99
		if not dog:
			ok = ok and bool(r["eye"]) == heard
		if not ok:
			_fail("HUD, %s on %s at %.0f m: tick %.1f (want %.1f), red %s, eye %s (want %s), fill %.2f" %
				["dog" if dog else "guard", row[0], row[1], r["tick"], row[2], r["red"], r["eye"], heard, r["fill"]])
			return false
	return true

# The eye itself (crouched only): its lid rims flash at a threshold above 100 when the real noise passes it.
func _eye_flashes(noise: float) -> bool:
	var eye: Node = _player.get_node("StealthEye")
	var src := EyeSrc.new()
	src.noise = noise
	_root.add_child(src)
	eye.call("setup", src)
	eye.set("_noise_over", false)
	eye.set("_rim_flash", 0.0)
	eye.set("_since", 99.0)
	eye.call("_process", 0.5)
	var flashed := float(eye.get("_rim_flash")) > 0.0
	eye.call("setup", _player.stealth)
	src.free()
	return flashed

# Walks (or runs) for a second from `at`; returns the player's noise at full pace.
func _walk(at: Vector3, run := false) -> float:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.set("_stamina", 1.0)
	await _ticks(30)
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	await _ticks(60)
	var noise: float = _player.stealth_noise
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return noise

# The farthest (m, on the ground) at which `who` still hears a step of `noise`, asked of its brain.
func _reach(who: Node3D, noise: float) -> float:
	var p := Heard.new()
	p.stealth_noise = noise
	_root.add_child(p)
	var lo := 0.5
	var hi := 80.0
	for i in 20:
		var mid := (lo + hi) * 0.5
		p.global_position = who.global_position + Vector3(0, 0, mid)
		var r: Dictionary = _brain._perceive_player(p) if who != _dog else _dog.perceive(p)
		if float(r["hear"]) >= 1.0 if who != _dog else bool(r["hear"]):
			lo = mid
		else:
			hi = mid
	p.free()
	return lo

func _run() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_slab(Vector3(40, -0.5, 0), Vector3(20, 1, 60))
	_slab(Vector3(-40, -0.5, 0), Vector3(20, 1, 60), "metal")
	_slab(Vector3(0, -0.5, 100), Vector3(200, 1, 200))   # ground for the guard's distances
	_map = FakeMap.new()
	_map.add_to_group("surface_map")
	_root.add_child(_map)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	var guard := _new_guard(Vector3(0, 0, 100))
	await _ticks(5)

	var walk := {}
	var far := {}
	var dog_far := {}
	var run_far := {}
	var run_dog := {}
	for name: String in FLOORS:
		_map.floor_name = name
		walk[name] = await _walk(LANE)
		if _player.stealth.surface != name:
			return _fail("the map says %s, stealth reads %s" % [name, _player.stealth.surface])
		far[name] = _reach(guard, walk[name])
		dog_far[name] = _reach(_dog, walk[name])
		var run := await _walk(LANE, true)
		run_far[name] = _reach(guard, run)
		run_dog[name] = _reach(_dog, run)
		print("%-8s walk: noise %.3f guard %.1f m dog %.1f m | run: noise %.3f guard %.1f m dog %.1f m" %
			[name, walk[name], far[name], dog_far[name], run, run_far[name], run_dog[name]])
	for d: Array in [["noise", walk], ["guard distance", far], ["dog distance", dog_far]]:
		var v: Dictionary = d[1]
		if not (v["gravel"] > v["concrete"] and v["concrete"] > v["dirt"] and v["concrete"] > v["grass"]):
			return _fail("%s should be gravel > concrete > dirt and grass: %s" % [d[0], v])
	for d: Array in [["walk, guard", far, GUARD_WALK], ["run, guard", run_far, GUARD_RUN], ["run, dog", run_dog, DOG_RUN]]:
		for name: String in FLOORS:
			if absf(float(d[1][name]) - float(d[2][name])) > 0.1:
				return _fail("%s on %s should carry %.2f m, carries %.2f m" % [d[0], name, d[2][name], d[1][name]])
	# Only a loud floor's own steps pass 1.
	var full := {"load": 1.0}
	var limp := {"limp": 2.0, "load": 1.0}
	var jolts := {"landing": true, "panting": 5.0, "bump": 5.0, "limp": 2.0}
	for name: String in ["concrete", "dirt", "grass", "sand"]:
		if Sense.noise("stand", "run", name, full) > 1.0 or Sense.noise("stand", "run", name, limp) > 1.0:
			return _fail("a run on %s with a full bag or hurt legs must stay within 1" % name)
	if Sense.noise("stand", "run", "concrete", full) != 1.0 or Sense.noise("stand", "run", "concrete", limp) != 1.0:
		return _fail("a run on concrete with a full bag or hurt legs should be exactly 1")
	if not is_equal_approx(Sense.noise("stand", "run", "gravel", limp), 1.25):
		return _fail("hurt legs must not push a gravel run past the gravel cap: %.3f" % Sense.noise("stand", "run", "gravel", limp))
	for name: String in ["concrete", "gravel", "glass"]:
		if Sense.noise("stand", "still", name, jolts) != 1.0:
			return _fail("a landing, panting or bump must not pass 1 on %s: %.3f" % [name, Sense.noise("stand", "still", name, jolts)])
	# The glass cap is the tunable, not glass's own 1.7.
	if not is_equal_approx(Sense.step_cap("glass"), float(GameData.load_data("stealth")["NOISE"]["stepMax"])):
		return _fail("a step on glass should cap at NOISE.stepMax, caps at %.3f" % Sense.step_cap("glass"))
	# The guard's own number: a full walk on concrete is half a sprint, so half of hearRunning.
	var half := float(_brain.cfg["hearRunning"]) * float(GameData.load_data("stealth")["NOISE"]["walk"])
	if absf(float(far["concrete"]) - half) > 0.5:
		return _fail("a walk on concrete should carry %.1f m, the guard hears it %.1f m" % [half, far["concrete"]])

	# A tagged floor wins over the map, both ways round.
	_map.floor_name = "grass"
	var on_metal := await _walk(TAGGED)
	if _player.stealth.surface != "metal" or on_metal <= float(walk["concrete"]):
		return _fail("the tagged metal floor should win over the map: %s, noise %.3f" % [_player.stealth.surface, on_metal])
	# The HUD past 30 m (a guard's threshold there is above 100): 35 m = 116.7, 43 m = 143, 50 m = 167 (out of reach).
	if not await _check_hud([["gravel", 35.0, 116.7, true], ["concrete", 35.0, -1.0, false], ["gravel", 50.0, -1.0, false],
			["metal", 35.0, 116.7, true], ["metal", 41.0, 136.7, true], ["glass", 43.0, 143.3, true]], false):
		return
	# The dog (35 m per 100): 39 m = 111; it tells the bar only within its hudRange unless it hears you.
	if not await _check_hud([["gravel", 39.0, 111.5, true], ["concrete", 39.0, -1.0, false], ["glass", 48.0, 137.2, true],
			["gravel", 50.0, -1.0, false]], true):
		return
	await _hud("gravel", 35.0)
	if not _eye_flashes(1.25):
		return _fail("the eye's rims should flash: noise 125 against the guard's 116.7")
	if _eye_flashes(1.0):
		return _fail("the eye's rims must not flash at noise 100 against 116.7")
	print("STEP NOISE SURFACE OK")
	quit(0)
