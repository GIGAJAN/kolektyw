# Headless test of the scrap cart (#850, scripts/scrap_cart.gd): grab and push, speeds empty / full, sprint and jump refused,
# a 20 cm step and a 0.7 m door stop it (and me), loading what the bag cannot hold, the exit (load comes home only from the
# exit), caught, save and load mid-raid, the host's side of a joint raid, and the cart's spot in the real depot 6.
#   godot --headless --path godot -s res://test/cart_test.gd --fixed-fps 60
# Prints "CART OK" (exit 0) or "CART FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Cart := preload("res://scripts/scrap_cart.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const PickupItem := preload("res://scripts/pickup_item.gd")

var _world: Node3D
var _player: CharacterBody3D
var _cart: CharacterBody3D
var _gs: Node
var _failed := false

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	_failed = true
	print("CART FAIL: ", why)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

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
	_world.add_child(b)

# A fresh world: floor, a player at z = 1.1 and the cart at the origin, both facing -z.
func _make(keep_saved := false) -> void:
	if not keep_saved:
		root.get_node("GameState").state["cart"] = {}
	for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, KEY_SPACE, KEY_E]:
		_key(k, false)
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(0, 0.02, 2.0)
	_world.add_child(_player)
	_cart = Cart.placed("plots")
	_world.add_child(_cart)
	await _ticks(20)

func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()

# W held for `seconds`; returns the metres the cart went.
func _push(seconds: float, extra: Array = []) -> float:
	var z0 := _cart.global_position.z
	for k: int in [KEY_W] + extra:
		_key(k as Key, true)
	await _ticks(int(seconds * 60.0))
	return z0 - _cart.global_position.z

func _stop_keys() -> void:
	for k in [KEY_W, KEY_S, KEY_SHIFT, KEY_SPACE]:
		_key(k, false)
	await _ticks(20)

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").autostart = false
	_gs.reset_state()
	var data: Dictionary = preload("res://scripts/game_data.gd").load_data("cart")["CART"]

	# 1. Grab, push 10 m, empty speed; sprint and jump refused; E lets go.
	await _make()
	if not _cart.grab(_player) or _player.get("cart") != _cart or _player.hands_free:
		return _fail("grab")
	var went := await _push(5.0, [KEY_SHIFT])
	var speed := _flat_speed()
	if went < 10.0 or absf(speed - float(data["pushSpeed"])) > 0.02:
		return _fail("empty: went %.2f m at %.2f m/s" % [went, speed])
	_key(KEY_SPACE, true)
	var top := 0.0
	for i in 40:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	if top > 0.05 or _player.get("_running"):
		return _fail("jumped %.2f m or ran" % top)
	if _player.global_position.distance_to(_cart.handle_spot()) > 0.05:
		return _fail("I am %.2f m off the handle" % _player.global_position.distance_to(_cart.handle_spot()))
	print("OK: pushed %.1f m at %.2f m/s with Shift held, jump refused (top %.2f m)" % [went, speed, top])
	await _stop_keys()
	_key(KEY_E, true)
	await _ticks(3)
	_key(KEY_E, false)
	if _cart.pusher != null or _player.get("cart") != null or not _player.hands_free:
		return _fail("E did not let go")

	# 2. Full load: the full speed. A turn is slowed.
	await _make()
	for i in 200:
		if not _cart.add_item("medal") or _cart.load_kg() > _cart.capacity() - 0.01:
			break
	_cart.load_ids.clear()
	var items: Dictionary = preload("res://scripts/game_data.gd").load_data("items")["ITEMS"]
	var heavy := ""
	for id in items:
		if heavy == "" or float(items[id]["weightKg"]) > float(items[heavy]["weightKg"]):
			heavy = id
	while _cart.add_item(heavy):
		pass
	while _cart.add_item("medal"):
		pass
	_cart.grab(_player)
	await _push(3.0)
	var full := _flat_speed()
	var k: float = _cart.load_kg() / _cart.capacity()
	var want: float = lerpf(float(data["pushSpeed"]), float(data["fullSpeed"]), k)
	if k < 0.98 or absf(full - want) > 0.02 or full > 1.65:
		return _fail("full: %.1f kg, %.2f m/s, want %.2f" % [_cart.load_kg(), full, want])
	await _stop_keys()
	_player.look(Vector2(-2000, 0))
	await _ticks(30)
	var turned := rad_to_deg(absf(_cart.rotation.y))
	if turned > 46.0 or turned < 20.0:
		return _fail("a half second flick turned the cart %.0f deg" % turned)
	print("OK: full load %.1f kg at %.2f m/s; a hard flick turns %.0f deg in 0.5 s" % [_cart.load_kg(), full, turned])

	# 3. A 20 cm step stops it; a 0.7 m door stops it, a 1.2 m one lets it through.
	await _make()
	_box(Vector3(0, 0.1, -5.0), Vector3(6, 0.2, 2))   # front face at z = -4
	await _ticks(2)
	_cart.grab(_player)
	await _push(5.0)
	var front: float = _cart.global_position.z - 0.66
	if front < -4.02 or front > -3.7 or _player.global_position.distance_to(_cart.handle_spot()) > 0.05 or _player.global_position.y > 0.05:
		return _fail("step: cart front at %.2f, me at %s" % [front, _player.global_position])
	print("OK: a 20 cm step (face z=-4) stops the cart, front at z=%.2f, me on the floor" % front)
	for gap: float in [0.7, 1.2]:
		await _make()
		for side: float in [-1.0, 1.0]:
			_box(Vector3(side * (gap * 0.5 + 2.0), 1.2, -4.0), Vector3(4, 2.4, 0.2))
		await _ticks(2)
		_cart.grab(_player)
		await _push(6.0)
		var cz: float = _cart.global_position.z
		if (gap < 1.0) != (cz > -3.3) or (gap < 1.0 and _player.global_position.z < -2.2):
			return _fail("door %.1f m: cart z %.2f, me z %.2f" % [gap, cz, _player.global_position.z])
		print("OK: door %.1f m: cart at z=%.2f, me at z=%.2f (wall at z=-4)" % [gap, cz, _player.global_position.z])
	# A wall right behind the handle: backing up does not push me through it.
	await _make()
	_box(Vector3(0, 1.2, 2.5), Vector3(4, 2.4, 0.2))
	await _ticks(2)
	_cart.grab(_player)
	_key(KEY_S, true)
	await _ticks(150)
	if _player.global_position.z > 2.4 - 0.34:
		return _fail("backing: me at z %.2f, wall face 2.4" % _player.global_position.z)

	# 4. Loading: too heavy for the bag goes on the cart; the bag window moves things both ways.
	_gs.reset_state()
	await _make()
	var cap: float = _gs.bag_capacity()
	while _gs.bag_weight() + float(items[heavy]["weightKg"]) <= cap:
		_gs.bag_add(heavy)
	_gs.bag_add("medal")
	var piece := PickupItem.new()
	piece.item_id = heavy
	piece.spot_id = "x1"
	piece.place_id = "plots"
	_world.add_child(piece)
	if not piece.net_take() or _cart.load_ids != [heavy]:
		return _fail("overflow did not go on the cart: %s" % [_cart.load_ids])
	var window := _player.get_node("BagWindow")
	window.selected = 0
	var n: int = (_gs.state["bag"] as Array).size()
	if not window.put_on_cart() or _cart.load_ids.size() != 2 or (_gs.state["bag"] as Array).size() != n - 1:
		return _fail("W: bag %d, cart %d" % [_gs.state["bag"].size(), _cart.load_ids.size()])
	if not window.take_from_cart() or _cart.load_ids.size() != 1 or (_gs.state["bag"] as Array).size() != n:
		return _fail("Z: bag %d, cart %d" % [_gs.state["bag"].size(), _cart.load_ids.size()])
	print("OK: %s (%.1f kg) past a bag of %.1f/%.0f kg lands on the cart; W and Z move it" % [heavy, float(items[heavy]["weightKg"]), _gs.bag_weight(), cap])

	# 5. Save and load mid-raid: position and load once.
	_cart.grab(_player)
	await _push(2.0)
	await _stop_keys()
	var at := _cart.global_position
	var loaded: Array = _cart.load_ids.duplicate()
	_gs.save_game()
	_gs.reset_state()
	_gs.load_game()
	await _make(true)
	if _cart.global_position.distance_to(at) > 0.01 or _cart.load_ids != loaded or _cart.get_node("Load").get_child_count() != loaded.size():
		return _fail("reload: at %s want %s, load %s want %s" % [_cart.global_position, at, _cart.load_ids, loaded])
	print("OK: reload keeps the cart at (%.1f, %.1f) with %d piece(s)" % [at.x, at.z, loaded.size()])

	# 6. Leaving: at the exit the load comes home; 30 m away it does not; caught loses it.
	for case: Array in [["near", 3.0], ["far", 30.0], ["cuffed", 3.0], ["caught", 3.0]]:
		_gs.reset_state()
		await _make()
		var run := RaidRun.new()
		run.place_id = "plots"
		run.vehicle_position = Vector3(float(case[1]), 0, 0)
		_world.add_child(run)
		_gs.bag_add("medal")
		_cart.add_item(heavy)
		_cart.add_item(heavy)
		var bag_kg: float = _gs.bag_weight()
		var cart_kg: float = _cart.load_kg()
		match String(case[0]):
			"caught":
				run.caught()
			"cuffed":
				_cart.grab(_player)
				run.cuffed(_player)
			_:
				run.leave_clean()
		var home: float = _gs.bag_weight()
		var want_home: float = bag_kg + cart_kg if case[0] == "near" else (bag_kg if case[0] == "far" else -1.0)
		if (want_home >= 0.0 and absf(home - want_home) > 0.01) or _cart.load_kg() > 0.0 or (case[0] == "caught" and home > bag_kg + 0.01):
			return _fail("%s: bag %.1f, cart %.1f, home %.1f" % [case[0], bag_kg, cart_kg, home])
		if case[0] != "cuffed" and (_gs.state["cart"] as Dictionary).has("plots"):
			return _fail("%s: the cart stays saved after the raid" % case[0])
		print("OK: %s: bag %.1f kg, cart %.1f kg, home %.1f kg" % [case[0], bag_kg, cart_kg, home])

	# caught() takes me home: wait for that and clear it away.
	await _ticks(180)
	if current_scene != null and current_scene != _world:
		current_scene.free()
	_world = null

	# 7. The host's side of a joint raid: first to grab holds it, one piece is taken back once.
	_gs.reset_state()
	await _make()
	var link := FakeLink.new()
	_world.add_child(link)
	_cart.net_loot = link
	_cart.net_op(2, "grab", {})
	_cart.net_op(3, "grab", {})
	_cart.net_op(3, "pose", {"pos": [9.0, 0.0, 9.0], "yaw": 0.0})
	_cart.net_op(2, "add", {"item": "medal"})
	_cart.net_op(2, "pose", {"pos": [1.0, 0.0, -1.0], "yaw": 0.5})
	_cart.net_op(2, "take", {"item": "medal"})
	_cart.net_op(3, "take", {"item": "medal"})
	if _cart.holder != 2 or _cart.global_position.x != 1.0 or link.given != [2] or not _cart.load_ids.is_empty():
		return _fail("host rules: holder %d at %s, given %s" % [_cart.holder, _cart.global_position, link.given])
	print("OK: host: first grab wins, only the holder moves it, one of two takes gets the piece")

	# 7b. Cuffed (#965): the host's side of a guest's catch, and his own catch far from a cart the guest pushes.
	var limit := float(data["caughtAfterPushS"])
	for case: Array in [["guest pushing", true], ["guest let go just now", true], ["guest let go long ago", false], ["host, guest pushing", false]]:
		_cart.holder = 0
		_cart.load_ids = ["medal"]
		_cart.net_op(2, "grab", {})
		if String(case[0]) in ["guest let go just now", "guest let go long ago"]:
			_cart.net_op(2, "release", {})
		if case[0] == "guest let go long ago":
			_cart.last_ago = limit + 1.0
		if case[0] == "host, guest pushing":
			await _ticks(5)
			_cart.cuffed_player()
		else:
			_cart.net_op(2, "caught", {})
		if _cart.load_ids.is_empty() != bool(case[1]) or (case[0] == "host, guest pushing" and _cart.holder != 2):
			return _fail("cuffed, %s: load %s, holder %d" % [case[0], _cart.load_ids, _cart.holder])
		print("OK: cuffed, %s: cart load %s" % [case[0], _cart.load_ids])
	# The guest's own machine asks the host and leaves its copy alone.
	link.guest = true
	_cart.holder = 0
	_cart.load_ids = ["medal"]
	_cart.cuffed_player()
	if link.sent != ["caught"]:
		return _fail("guest cuffed sends %s" % [link.sent])
	link.guest = false
	print("OK: a cuffed guest asks the host (%s)" % [link.sent])

	# 8. The real depot 6: the cart stands free by the bike and can be pushed along.
	_gs.reset_state()
	_gs.state["cart_repaired"] = true  # the wreck at home is paid for (#852)
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	current_scene = _world
	await _ticks(30)
	_cart = _world.get_node("ScrapCart")
	_player = _world.get_node("Player")
	var exit_at: Vector3 = _world.get_node("RaidRun").vehicle_position
	var from_exit := _cart.global_position.distance_to(exit_at)
	if from_exit > float(data["exitRadiusM"]) or not _cart.grab(_player):
		return _fail("depot: %.1f m from the exit, grab refused" % from_exit)
	var start := _cart.global_position
	_key(KEY_W, true)
	await _ticks(360)
	_key(KEY_W, false)
	var road := Vector2(_cart.global_position.x - start.x, _cart.global_position.z - start.z).length()
	if road < 5.0:
		return _fail("depot: went only %.1f m from %s" % [road, start])
	print("OK: depot 6: %.1f m from the exit at the start, pushed %.1f m to %s" % [from_exit, road, _cart.global_position])

	# ...and along the road outside the works fence, 10 s heading north.
	_cart.release()
	await _ticks(5)
	_cart.position = Vector3(31.5, 0.0, 45.0)
	_cart.rotation.y = PI
	_player.global_position = Vector3(31.5, 0.02, 43.9)
	await _ticks(10)
	if not _cart.grab(_player):
		return _fail("road: grab refused")
	_key(KEY_W, true)
	await _ticks(600)
	_key(KEY_W, false)
	var along: float = _cart.global_position.z - 45.0
	if along < 22.0:
		return _fail("road: only %.1f m, stopped at %s" % [along, _cart.global_position])
	print("OK: depot 6 road: %.1f m in 10 s, cart at %s" % [along, _cart.global_position])

	DirAccess.remove_absolute("user://save.json")
	print("CART OK")
	quit(0)

# Stands in for NetLoot on the host.
class FakeLink extends Node:
	var cart: Node
	var given: Array = []
	var guest := false
	var sent: Array = []
	func is_host() -> bool:
		return not guest
	func my_id() -> int:
		return 2 if guest else 1
	func cart_send(op: String, _data: Dictionary) -> void:
		sent.append(op)
	func has_player(_id: int) -> bool:
		return true
	func cart_broadcast(_entry: Dictionary) -> void:
		pass
	func cart_to(id: int, op: String, _data: Dictionary) -> void:
		if op == "give":  # "busy" to a late grabber (#852) is not a piece
			given.append(id)
