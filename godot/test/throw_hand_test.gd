# Headless test of the throwing hand (#324, every kind since #837): fp_left_hand.gd on a real player, the real key.
# It is there only while G is held with something to throw in the bag, with that thing in its fist; letting go: a short swing with
# an empty hand, then nothing; the camera does not move; an empty bag: no hand. How it holds things: fp_second_hand_test.gd.
#   godot --headless --path godot --fixed-fps 60 -s res://test/throw_hand_test.gd
# Prints the numbers, then "THROW HAND OK" (exit 0) or "THROW HAND FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")

var _fails: Array[String] = []
var _gs: Node
var _hand: Node3D
var _throwing: Throwing

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _hold(frames: int, bag: Array, kind: String) -> void:
	_gs.state["bag"].clear()
	for id: String in bag:
		_gs.bag_add(id)
	_gs.state["throwKind"] = kind
	Input.action_press("throw")
	await _frames(frames)

func _run() -> void:
	_gs = root.get_node("GameState")
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	place.add_child(ground)
	var player := PlayerScene.instantiate() as Node3D
	place.add_child(player)
	await _frames(40)
	_hand = player.find_children("LeftHand", "", true, false)[0]
	_throwing = _hand.get("_throwing")
	var sausage := _throwing._hand_of("sausage")
	var camera := player.get_node("Head/Camera3D") as Camera3D
	_check(not _hand.visible and not sausage.visible, "a hand before anything was held")

	await _hold(20, [], "sausage")
	_check(not _hand.visible, "a hand with an empty bag")
	Input.action_release("throw")
	await _frames(5)
	await _hold(20, ["stone", "sausage"], "stone")
	_check(_throwing.holding and _throwing.kind == "stone" and _hand.visible and _hand.get("item") == "stone" and not sausage.visible, "no hand round the chosen stone")
	_throwing.switch_kind(1)
	await _frames(5)
	_check(_hand.visible and sausage.visible and _hand.get("item") == "sausage", "switching to the sausage does not put it in the hand")
	_throwing.switch_kind(1)
	await _frames(5)
	_check(_hand.get("item") == "stone" and not sausage.visible, "switching back leaves the sausage in the hand")
	_throwing.cancel()
	Input.action_release("throw")
	await _frames(40)
	_check(not _hand.visible, "the hand stays up after putting the stone away")

	var view := camera.global_transform
	await _hold(20, ["sausage"], "sausage")
	var early := _fist_ahead()
	await _frames(80)
	_check(_hand.visible and sausage.visible, "holding the key does not show the hand and the sausage")
	var drawn := _fist_ahead()
	var off := sausage.global_position.distance_to(_fist())
	print("THROW HAND fist ahead of the eyes: at first %.2f m, drawn back %.2f m; sausage's middle %.1f cm from the fist" % [early, drawn, off * 100.0])
	_check(drawn < early - 0.05, "the hand is not drawn back")
	_check(off < 0.09, "the sausage is %.1f cm from the fist" % (off * 100.0))
	Input.action_release("throw")
	await _frames(2)
	_check(_hand.visible and not sausage.visible, "just after the throw there should be an empty hand")
	var far := 0.0
	var n := 2
	while _hand.visible and n < 120:
		far = maxf(far, _fist_ahead())
		await process_frame
		n += 1
	print("THROW HAND swings to %.2f m, gone %.2f s after letting go" % [far, n / 60.0])
	_check(far > drawn + 0.15, "no swing forward")
	_check(n < 45, "the hand stays for %.2f s" % (n / 60.0))
	_check(not (_gs.state["bag"] as Array).has("sausage"), "the sausage is still in the bag")
	_check(camera.global_transform.is_equal_approx(view), "the camera moved with the throw")
	if _fails.is_empty():
		print("THROW HAND OK")
	for f in _fails:
		print("THROW HAND FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _fist() -> Vector3:
	return _hand.global_transform * (_hand.get("_rig") as Node3D).transform * (_hand.get("_fist") as Vector3)

func _fist_ahead() -> float:
	return -(_hand.global_transform.affine_inverse() * _fist()).z
