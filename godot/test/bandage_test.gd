# Headless test of the bandage (#771) and the dressing pack (#784): player_health.gd start_use, the bag window's use / throw keys, the loot spot's data.
#   godot --headless --path godot --fixed-fps 60 -s res://test/bandage_test.gd
# Prints "BANDAGE OK" (exit 0) or "BANDAGE FAIL: <reason>" (exit 1). The arms and the rustle are not seen or heard here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")

var _root: Node3D
var _player: CharacterBody3D
var _gs: Node
var _health: Node
var _bag: Node
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_root = Node3D.new()
	root.add_child(_root)
	current_scene = _root
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_root.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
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

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _count(id := "bandage") -> int:
	return (_gs.state["bag"] as Array).count(id)

# legs / arms HP and a bag holding `n` bandages, standing still
func _set_up(legs: float, arms: float, n: int) -> void:
	_bag.close()
	_health.cancel_use()
	_gs.state["health"] = {"legs": legs, "arms": arms}
	_gs.state["bag"] = []
	for i in n:
		_gs.bag_add("bandage")
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(30)

# Open the bag, choose piece 0 and press `code`
func _in_bag(code: Key) -> void:
	_bag.open()
	_bag.select(0)
	await process_frame
	_tap(code)
	await process_frame

func _said() -> String:
	var caption: Variant = _health.get("_caption")
	return "" if caption == null or not caption.visible else String(caption.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b, "")).replace("\n", " ")

func _run() -> void:
	await _ticks(5)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_health = _player.get_node("Health")
	_bag = _player.get_node("BagWindow")
	var item: Dictionary = GameData.load_data("health")["ITEMS"]["bandage"]
	var thing: Dictionary = GameData.load_data("items")["ITEMS"]["bandage"]
	_check(float(item["heal"]) == 20.0 and float(item["useSeconds"]) == 4.0 and int(item["priceRub"]) == 15, "numbers: %s" % str(item))
	_check(float(thing["weightKg"]) == 0.1, "weight %s" % thing["weightKg"])

	# standing still: Enter in the bag, 4 s, legs 20 -> 40
	await _set_up(20, 40, 2)
	await _in_bag(KEY_ENTER)
	_check(not _bag.is_open and _health.using == "bandage", "Enter on a bandage should close the bag and start using it")
	var hands: Node = _player.get("_hands")
	_check(hands.get("_medicine") != null, "no gauze roll in the hand")
	await _ticks(230)
	_check(_health.hp("legs") == 20.0 and _count() == 2, "healed before 4 s: legs %.0f" % _health.hp("legs"))
	await _ticks(20)
	print("still 4 s: legs %.0f/60, arms %.0f/40, bandages %d, said '%s'" % [_health.hp("legs"), _health.hp("arms"), _count(), _said()])
	_check(_health.hp("legs") == 40.0 and _health.hp("arms") == 40.0 and _count() == 1, "legs 40 and one bandage expected")
	_check(_said() == "Zabandażowałeś nogę", "done line '%s'" % _said())
	_check(hands.get("_medicine") == null or (hands.get("_medicine") as Node).is_queued_for_deletion(), "the roll stayed in the hand")

	# moving at 2 s: nothing happens
	await _set_up(20, 40, 1)
	_check(_health.start_use("bandage"), "start_use refused")
	await _ticks(120)
	_key(KEY_W, true)
	await _ticks(30)
	_key(KEY_W, false)
	await _ticks(200)
	print("moved at 2 s: legs %.0f, bandages %d, walked %.2f m" % [_health.hp("legs"), _count(), _player.global_position.length()])
	_check(_health.hp("legs") == 20.0 and _count() == 1 and _health.using == "", "moving should interrupt and keep the bandage")

	# Esc interrupts; a guard's cuffs interrupt
	await _set_up(20, 40, 1)
	_health.start_use("bandage")
	await _ticks(60)
	_tap(KEY_ESCAPE)
	await _ticks(2)
	_check(_health.using == "" and _count() == 1, "Esc should stop it")
	_health.start_use("bandage")
	await _ticks(60)
	_player.cuffs.grabbed = true
	await _ticks(2)
	_check(_health.using == "" and _count() == 1, "being caught should stop it")
	_player.cuffs.grabbed = false

	# full HP: not used, the line said
	await _set_up(60, 40, 1)
	await _in_bag(KEY_ENTER)
	await _ticks(5)
	print("full HP: using '%s', bandages %d, said '%s'" % [_health.using, _count(), _said()])
	_check(_health.using == "" and _count() == 1 and _said() == "Nic ci nie jest", "full HP should refuse")

	# never above full
	await _set_up(55, 40, 1)
	_health.start_use("bandage")
	await _ticks(260)
	print("legs 55 -> %.0f" % _health.hp("legs"))
	_check(_health.hp("legs") == 60.0 and _count() == 0, "legs 55 should give 60")

	# the more hurt zone by share: legs 30/60 (0.5), arms 10/40 (0.25)
	await _set_up(30, 10, 1)
	_health.start_use("bandage")
	await _ticks(260)
	print("legs 30, arms 10 -> legs %.0f, arms %.0f, said '%s'" % [_health.hp("legs"), _health.hp("arms"), _said()])
	_check(_health.hp("legs") == 30.0 and _health.hp("arms") == 30.0 and _said() == "Zabandażowałeś rękę", "the arms should get it")

	# throwing out: Delete and right click for medicine, Enter still for everything else
	await _set_up(20, 40, 1)
	await _in_bag(KEY_DELETE)
	_check(_count() == 0 and _health.using == "" and (_gs.dropped_in(root.get_node("Places").current) as Array).size() == 1, "Delete should throw the bandage out")
	_bag.close()
	await _set_up(20, 40, 1)
	_bag.open()
	_bag.select(0)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	Input.flush_buffered_events()
	await process_frame
	_check(_count() == 0, "right click should throw the bandage out")
	_bag.close()
	await _set_up(20, 40, 0)
	_gs.bag_add("stone")
	await _in_bag(KEY_ENTER)
	_check((_gs.state["bag"] as Array).is_empty() and _bag.is_open, "Enter should still throw a stone out")
	_bag.close()

	await _dressing()

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("BANDAGE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("BANDAGE FAIL: " + f)
		quit(1)

# The dressing (#784): +35 after 7 s, the same rules as the bandage, each mends its own amount
func _dressing() -> void:
	var item: Dictionary = GameData.load_data("health")["ITEMS"]["dressing"]
	var thing: Dictionary = GameData.load_data("items")["ITEMS"]["dressing"]
	_check(float(item["heal"]) == 35.0 and float(item["useSeconds"]) == 7.0 and int(item["priceRub"]) == 40 and float(thing["weightKg"]) == 0.2, "dressing numbers: %s %s" % [item, thing])

	await _set_up(20, 40, 0)
	_gs.bag_add("dressing")
	await _in_bag(KEY_ENTER)
	_check(not _bag.is_open and _health.using == "dressing", "Enter on a dressing should start using it")
	_check((_player.get("_hands") as Node).get("_medicine") != null, "no pack in the hand")
	await _ticks(410)
	_check(_health.hp("legs") == 20.0 and _count("dressing") == 1, "dressing healed before 7 s")
	await _ticks(20)
	print("dressing still 7 s: legs %.0f/60, dressings %d, said '%s'" % [_health.hp("legs"), _count("dressing"), _said()])
	_check(_health.hp("legs") == 55.0 and _count("dressing") == 0 and _said() == "Opatrzyłeś nogę", "legs 55 expected")

	await _set_up(20, 40, 0)
	_gs.bag_add("dressing")
	_health.start_use("dressing")
	await _ticks(180)
	_key(KEY_W, true)
	await _ticks(30)
	_key(KEY_W, false)
	await _ticks(300)
	print("dressing, moved at 3 s: legs %.0f, dressings %d" % [_health.hp("legs"), _count("dressing")])
	_check(_health.hp("legs") == 20.0 and _count("dressing") == 1 and _health.using == "", "moving should keep the dressing")

	await _set_up(40, 40, 0)
	_gs.bag_add("dressing")
	_health.start_use("dressing")
	await _ticks(440)
	print("dressing, legs 40 -> %.0f" % _health.hp("legs"))
	_check(_health.hp("legs") == 60.0 and _count("dressing") == 0, "legs 40 should give 60, not 75")

	await _set_up(60, 40, 0)
	_gs.bag_add("dressing")
	_check(not _health.start_use("dressing") and _count("dressing") == 1 and _said() == "Nic ci nie jest", "full HP should refuse the dressing")

	await _set_up(5, 40, 1)
	_gs.bag_add("dressing")
	_health.start_use("bandage")
	await _ticks(260)
	var after_bandage := float(_health.hp("legs"))
	_health.start_use("dressing")
	await _ticks(440)
	print("both in the bag: legs 5 -> %.0f (bandage) -> %.0f (dressing)" % [after_bandage, _health.hp("legs")])
	_check(after_bandage == 25.0 and _health.hp("legs") == 60.0 and _count() == 0 and _count("dressing") == 0, "each should heal its own amount")
