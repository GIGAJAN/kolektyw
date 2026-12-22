# Headless test of the quick heal key (#787): player_health.gd quick_heal, data/health.json QUICK, the key in data/controls.json.
#   godot --headless --path godot --fixed-fps 60 -s res://test/quick_heal_test.gd
# Prints "QUICK HEAL OK" (exit 0) or "QUICK HEAL FAIL: <reason>" (exit 1). The arms and the rustle are not seen or heard here.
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

# legs / arms HP and the bag's contents, standing still
func _set_up(legs: float, arms: float, bag: Array) -> void:
	_health.cancel_use()
	_gs.state["health"] = {"legs": legs, "arms": arms}
	_gs.state["bag"] = []
	for id: String in bag:
		_gs.bag_add(id)
	if _health.get("_caption") != null:
		_health.get("_caption").visible = false
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(30)

func _bag_now() -> Array:
	return _gs.state["bag"]

func _said() -> String:
	var caption: Variant = _health.get("_caption")
	return "" if caption == null or not caption.visible else String(caption.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b, "")).replace("\n", " ")

# H pressed: what is being used, what was said
func _press(what: String, using: String, said: String, code := KEY_H) -> void:
	_tap(code)
	await _ticks(2)
	print("%s: legs %.0f, arms %.0f, bag %s -> using '%s', said '%s'" % [what, _health.hp("legs"), _health.hp("arms"), _bag_now(), _health.using, _said()])
	_check(_health.using == using and _said() == said, "%s: using '%s', said '%s'" % [what, _health.using, _said()])

func _run() -> void:
	await _ticks(5)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_health = _player.get_node("Health")
	var controls := preload("res://scripts/controls.gd")
	controls.register({})
	_check(controls.key_of("quick_heal") == KEY_H, "quick_heal is not on H")
	var items: Dictionary = GameData.load_data("health")["ITEMS"]
	var nothing := "Nie masz czym się opatrzyć"

	# hurt legs, a bandage: used, healed after its time
	await _set_up(30, 40, ["vodka", "bandage"])
	await _press("legs hurt", "bandage", "")
	await _ticks(int(float(items["bandage"]["useSeconds"]) * 60.0) + 10)
	print("after its time: legs %.0f, bag %s" % [_health.hp("legs"), _bag_now()])
	_check(_health.hp("legs") == 30.0 + float(items["bandage"]["heal"]) and _bag_now() == ["vodka"], "bandage: legs %.0f, bag %s" % [_health.hp("legs"), _bag_now()])

	# bad legs: the splint before the bandage and the dressing
	await _set_up(10, 40, ["bandage", "dressing", "splint"])
	await _press("legs bad", "splint", "")
	# already splinted: the legs count as hurt
	_health.cancel_use()
	_gs.state["health"]["splint"] = true
	await _press("splinted", "bandage", "")

	# arms bad, legs hurt, one dressing: it goes to the arms
	await _set_up(30, 8, ["dressing"])
	await _press("arms bad", "dressing", "")
	await _ticks(int(float(items["dressing"]["useSeconds"]) * 60.0) + 10)
	_check(_health.hp("arms") == minf(40.0, 8.0 + float(items["dressing"]["heal"])) and _health.hp("legs") == 30.0 and _bag_now().is_empty(), "dressing: legs %.0f arms %.0f" % [_health.hp("legs"), _health.hp("arms")])

	# the worse zone first: bad arms get the dressing although the legs would take a bandage
	await _set_up(30, 8, ["bandage", "dressing"])
	await _press("arms worse", "dressing", "")
	# bad with only a bandage: still better than nothing; hurt with only a dressing: saved for later
	await _set_up(10, 40, ["bandage"])
	await _press("bad, bandage only", "bandage", "")
	await _set_up(30, 40, ["dressing"])
	await _press("hurt, dressing only", "", nothing)

	await _set_up(60, 40, ["bandage", "dressing", "splint"])
	await _press("healthy", "", "Nic ci nie jest")
	await _set_up(10, 40, [])
	await _press("empty bag", "", nothing)
	await _set_up(10, 40, ["vodka"])
	await _press("vodka only", "", nothing)

	# cuffed, grabbed, on a ladder, pushing the cart, a screen open (paused, or the player's input off): nothing
	await _set_up(30, 40, ["bandage"])
	_player.cuffs.cuffed = true
	_health.quick_heal()
	_check(_health.using == "" and _said() == "", "cuffed")
	_player.cuffs.cuffed = false
	_player.cuffs.grabbed = true
	_health.quick_heal()
	_check(_health.using == "" and _said() == "", "grabbed")
	_player.cuffs.grabbed = false
	_player.get("_ladder").active = true
	_health.quick_heal()
	_check(_health.using == "" and _said() == "", "ladder")
	_player.get("_ladder").active = false
	var cart := Node.new()
	_player.cart = cart
	_health.quick_heal()
	_check(_health.using == "" and _said() == "", "cart")
	_player.cart = null
	cart.free()
	paused = true
	_tap(KEY_H)
	await process_frame
	paused = false
	_check(_health.using == "" and _said() == "", "paused")
	_player.set_process_input(false)
	await _press("input off", "", "")
	_player.set_process_input(true)

	# holding H (and pressing again while busy) takes one thing
	await _set_up(30, 40, ["bandage", "bandage"])
	_key(KEY_H, true)
	await _ticks(120)
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_H
	echo.pressed = true
	echo.echo = true
	Input.parse_input_event(echo)
	_key(KEY_H, false)
	_tap(KEY_H)  # a second press must not start the time over
	await _ticks(130)
	_key(KEY_H, true)
	await _ticks(300)
	_key(KEY_H, false)
	print("held H: legs %.0f, bag %s" % [_health.hp("legs"), _bag_now()])
	_check(_bag_now() == ["bandage"] and _health.hp("legs") == 50.0, "held H: legs %.0f, bag %s" % [_health.hp("legs"), _bag_now()])

	# a key changed in the settings
	controls.rebind("quick_heal", KEY_J)
	await _set_up(30, 40, ["bandage"])
	await _press("old key", "", "")
	await _press("new key", "bandage", "", KEY_J)
	controls.reset()

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("QUICK HEAL OK")
		quit(0)
	else:
		for f in _fails:
			printerr("QUICK HEAL FAIL: " + f)
		quit(1)
