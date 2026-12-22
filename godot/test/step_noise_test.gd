# Headless test of step noise by real speed (#931): the pure curve, then the real player: full pace (walk, run, crouch,
# bad legs) as loud as before, scraping along a wall softer, into it silent, starting off in between, a landing never softened.
#   godot --headless --path godot -s res://test/step_noise_test.gd --fixed-fps 60
# Prints "STEP NOISE OK" (exit 0) or "STEP NOISE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Sense := preload("res://scripts/stealth_sense.gd")

var _root: Node3D
var _player: CharacterBody3D
var _gs: Node
var _bad := false


func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and not _bad:
		_bad = true
		print("STEP NOISE FAIL: ", why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)

# Hold these keys from a stand for two seconds, then read your noise.
func _noise(keys: Array) -> float:
	for k in [KEY_W, KEY_SHIFT, KEY_C]:
		_key(k, false)
	_player.global_position = Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_player.set("_crouch_toggle", false)
	_player.set("_stamina", 1.0)
	await _ticks(30)
	for k: Key in keys:
		_key(k, true)
	await _ticks(90)
	return _player.stealth_noise

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").autostart = false
	_gs.reset_state()
	_root = Node3D.new()
	root.add_child(_root)
	current_scene = _root
	_box(Vector3(0, -0.5, 0), Vector3(300, 1, 300))

	# The curve: floor 0.2 up to 25 %, all of it from 100 %, rising in between.
	_check(Sense.pace_factor(0.0) == 0.2 and Sense.pace_factor(0.25) == 0.2 and Sense.pace_factor(1.0) == 1.0 and Sense.pace_factor(1.4) == 1.0,
		"pace_factor ends")
	_check(absf(Sense.pace_factor(0.625) - 0.6) < 0.001, "pace_factor middle %.3f" % Sense.pace_factor(0.625))
	_check(Sense.noise("stand", "walk", "concrete", {"pace": 0.3, "landing": true}) == Sense.noise("stand", "still", "concrete", {"landing": true}),
		"a landing is not softened")
	_check(Sense.noise("stand", "slide", "concrete", {"pace": 0.3}) == Sense.noise("stand", "slide", "concrete"), "a slide is not softened")

	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	await _ticks(10)
	var walk := await _noise([KEY_W])
	var run := await _noise([KEY_W, KEY_SHIFT])
	var creep := await _noise([KEY_C, KEY_W])
	_check(absf(walk - 0.5) < 0.001 and absf(run - 1.0) < 0.001 and absf(creep - 0.12) < 0.001,
		"full pace: walk %.3f, run %.3f, crouch %.3f" % [walk, run, creep])

	_gs.state["health"] = {"legs": 10.0}
	var limp := await _noise([KEY_W])
	_check(absf(limp - 0.8) < 0.001, "bad legs at their own full pace should stay 0.8, got %.3f" % limp)
	_gs.state["health"] = {}

	# The first tick of starting off is softer than the walk it becomes.
	await _noise([])
	_key(KEY_W, true)
	var first := 0.0
	for i in 20:
		await physics_frame
		await process_frame
		if _player.stealth_noise > 0.0:
			first = _player.stealth_noise
			break
	_check(first > 0.0 and first < walk, "starting off: %.3f" % first)

	# Walking straight into a wall: your feet go nowhere, nothing to hear. At a slant you scrape along it at part speed.
	_box(Vector3(0, 1.5, -2.0), Vector3(60, 3, 0.4))
	var wall := await _noise([KEY_W])
	_check(wall == 0.0, "pushing into a wall: %.3f" % wall)
	_player.rotation.y = deg_to_rad(30.0)  # half of 4 m/s goes along the wall
	var along := await _noise([KEY_W])
	_check(along > 0.15 and along < 0.35, "along the wall at half speed should be about 0.23, got %.3f" % along)

	print("full pace: walk %.3f, run %.3f, crouch %.3f, bad legs %.3f | first tick %.3f | wall %.3f, along it %.3f" % [walk, run, creep, limp, first, wall, along])
	DirAccess.remove_absolute("user://save.json")
	if not _bad:
		print("STEP NOISE OK")
	quit(1 if _bad else 0)
