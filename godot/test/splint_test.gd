# Headless test of the splint (#785): player_health.gd (use, the "hurt instead of bad" rule, sleep, save, a fall).
#   godot --headless --path godot --fixed-fps 60 -s res://test/splint_test.gd
# Prints "SPLINT OK" (exit 0) or "SPLINT FAIL: <reason>" (exit 1). The arms and the rustle are not seen or heard here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")

var _player: CharacterBody3D
var _gs: Node
var _health: Node
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	world.add_child(_player)
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _count() -> int:
	return (_gs.state["bag"] as Array).count("splint")

func _set_up(legs: float) -> void:
	_health.cancel_use()
	_gs.state["health"] = {"legs": legs, "arms": 40.0}
	_gs.state["bag"] = []
	_gs.bag_add("splint")
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(30)

func _now(when: String) -> void:
	print("%s: legs %.0f/60, level %d, sprint %s, slide %s, speed x%.2f, noise x%.2f, splint %s" % [when, _health.hp("legs"), _health.level("legs"),
		_health.can_sprint(), _health.can_slide(), _health.speed_factor(), _health.noise_factor(), _health.splinted()])

func _said() -> String:
	var caption: Variant = _health.get("_caption")
	return "" if caption == null or not caption.visible else String(caption.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b, "")).replace("\n", " ")

func _run() -> void:
	await _ticks(5)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_health = _player.get_node("Health")
	var cfg: Dictionary = GameData.load_data("health")
	var item: Dictionary = cfg["ITEMS"]["splint"]
	var thing: Dictionary = GameData.load_data("items")["ITEMS"]["splint"]
	_check(float(item["heal"]) == 10.0 and float(item["useSeconds"]) == 10.0 and int(item["priceRub"]) == 25 and float(thing["weightKg"]) == 0.8, "numbers: %s %s" % [item, thing])
	var hurt_speed := 1.0 - float(cfg["LEGS"]["slowPerLevel"])
	var hurt_noise := float(cfg["LIMP"]["noise"][1])

	# bad legs: 10 s standing still
	await _set_up(10)
	_now("before")
	_check(not _health.can_sprint() and not _health.can_slide(), "legs 10 should refuse sprint and slide")
	_check(_health.start_use("splint"), "start_use refused on bad legs")
	var hands: Node = _player.get("_hands")
	_check(hands.get("_medicine") != null, "no slats in the hand")
	await _ticks(590)
	_check(_health.hp("legs") == 10.0 and _count() == 1, "done before 10 s")
	await _ticks(30)
	_now("after 10 s")
	_check(_health.hp("legs") == 20.0 and _count() == 0 and _said() == "Założyłeś łubki", "legs 20, splint gone from the bag, line '%s'" % _said())
	_check(_health.can_sprint() and _health.can_slide(), "sprint and slide expected")

	# very low legs: still "bad" by HP after +10, but everything behaves as "hurt"
	await _set_up(4)
	_health.start_use("splint")
	await _ticks(620)
	_now("from 4")
	_check(_health.hp("legs") == 14.0 and _health.level("legs") == 1 and _health.can_sprint() and _health.can_slide(), "14 HP in a splint should count as hurt")
	_check(is_equal_approx(_health.speed_factor(), hurt_speed) and is_equal_approx(_health.noise_factor(), hurt_noise), "speed and noise should be the hurt values")

	# save and load keep it
	_gs.save_game()
	_gs.state["health"] = {}
	_gs.load_game()
	_now("loaded")
	_check(_health.splinted() and _health.hp("legs") == 14.0 and _health.can_sprint(), "the splint did not survive save / load")
	# a second one is refused, a nap keeps it, a long sleep takes it off
	_gs.state["bag"] = ["splint"]
	_check(not _health.start_use("splint") and _count() == 1, "a second splint should be refused")
	var long_from := 360.0  # the bed's long sleep
	_health.rest(long_from - 1.0, long_from)
	_check(_health.splinted(), "a nap took the splint off")
	var note: String = _health.rest(long_from, long_from)
	_now("long sleep (%s)" % note)
	_check(not _health.splinted() and _health.hp("legs") == 60.0, "long sleep: splint off, 14 + 50 -> 60")
	# the sleep's budget goes to the arms first: legs left bad have no splint any more
	_gs.state["health"] = {"legs": 10.0, "arms": 0.0, "splint": true}
	_health.rest(long_from, long_from)
	_now("sleep with arms 0")
	_check(not _health.splinted() and _health.hp("legs") == 20.0 and _health.hp("arms") == 40.0, "arms 0 -> 40, legs 10 -> 20")

	# hurt legs: not used
	await _set_up(40)
	_check(not _health.start_use("splint") and _count() == 1 and _said() == "Łubki nic tu nie dadzą" and _health.hp("legs") == 40.0, "hurt legs should refuse: '%s'" % _said())

	# moving at 5 s: nothing
	await _set_up(10)
	_health.start_use("splint")
	await _ticks(300)
	_key(KEY_W, true)
	await _ticks(30)
	_key(KEY_W, false)
	await _ticks(400)
	_now("moved at 5 s")
	_check(_health.hp("legs") == 10.0 and _count() == 1 and not _health.splinted() and _health.using == "", "moving should interrupt and keep the splint")

	# a smaller hit keeps it, the fall that empties the legs removes it
	_gs.state["health"] = {"legs": 30.0, "arms": 40.0, "splint": true}
	_health.hurt("legs", 20.0)
	_now("hit to 10")
	_check(_health.splinted() and _health.can_sprint(), "a hit that leaves HP should keep the splint")
	_health.fell(3.0)
	_now("fall")
	_check(_health.hp("legs") == 0.0 and not _health.splinted() and not _health.can_sprint(), "a fall to 0 should remove the splint")

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("SPLINT OK")
		quit(0)
	else:
		for f in _fails:
			printerr("SPLINT FAIL: " + f)
		quit(1)
