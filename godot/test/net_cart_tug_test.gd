# The guest's press of Space on a wedged cart on a slow computer (#1311): the host sees the one jerk and hears its knock,
# and the guest keeps the handle. Two computers in one process, with the helpers of test/net_cart_leave_test.gd.
#   godot --headless --path godot -s res://test/net_cart_tug_test.gd --fixed-fps 60
# Prints "NET CART TUG OK" (exit 0) or "NET CART TUG FAIL: <reason>" (exit 1).
extends "res://test/net_cart_leave_test.gd"

const CountedTug := preload("res://test/cart_tug_test.gd").CountedTug
const LOOKS := [1, 3, 40]   # looks of the search in one tick, as in cart_tug_slow_test.gd

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("NET CART TUG FAIL: ", why)

func _end() -> void:
	_keys([])
	if _fails.is_empty():
		print("NET CART TUG OK")
	quit(0 if _fails.is_empty() else 1)

# A 10 cm rod under the cart, between its floor points: astride it no key moves the cart.
func _rod(s: Dictionary) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.10, 0.02)
	shape.shape = box
	body.add_child(shape)
	body.position = CART_AT + Vector3(0.0, 0.05, -0.11)
	s["world"].add_child(body)

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").reset_state()
	_port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 900 + OS.get_process_id() % 300
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	for looks: int in LOOKS:
		for held: bool in [false, true]:
			await _press(looks, held)
	_end()

func _press(looks: int, held: bool) -> void:
	var what := "%d looks a tick, W %s" % [looks, "held" if held else "let go"]
	var pair: Array = await _room()
	var h: Dictionary = pair[0]
	var g: Dictionary = pair[1]
	_rod(h)
	_rod(g)
	var mine := _cart(g)
	var his := _cart(h)
	CountedTug.looks = looks
	mine.tug = CountedTug.new(mine)
	_drive(g)
	(g["player"] as Node3D).global_position = mine.handle_spot() + Vector3.UP * 0.02
	await _ticks(20)
	mine.call("_on_handle")
	_check(await _until(func(): return mine.pusher == g["player"] and his.holder == g["net"].my_id()), "%s: the guest did not get the handle" % what)
	_keys(["move_forward"])
	_check(await _until(func(): return mine.tug.offered), "%s: not offered" % what)
	if not held:
		_keys([])
		await _ticks(2)
	var was := mine.global_transform
	var knocks: int = his.sound.clank_count
	Input.action_press("jump")
	await _ticks(3)
	Input.action_release("jump")
	await _until(func(): return not mine.tug.busy, 10000)
	_keys([])
	await _ticks(60)
	# Astride the rod the nearest free place is the same spot, turned.
	var metres := mine.global_position.distance_to(was.origin)
	var turned := rad_to_deg(absf(angle_difference(was.basis.get_euler().y, mine.global_rotation.y)))
	_check(mine.tug.tugs == 1 and (metres > 0.1 or turned > 10.0), "%s: %d jerks, moved %.2f m, turned %.0f deg" % [what, mine.tug.tugs, metres, turned])
	_check(his.sound.clank_count == knocks + 1, "%s: the host heard %d knocks" % [what, his.sound.clank_count - knocks])
	_check(mine.pusher == g["player"] and his.holder == g["net"].my_id(), "%s: the guest lost the handle" % what)
	_same(g, h, "%s: %d jerk, %.2f m and %.0f deg" % [what, mine.tug.tugs, metres, turned])
	await _close()
