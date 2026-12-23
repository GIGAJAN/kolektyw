# Headless test of the second hand (#837, scripts/fp_left_hand.gd) with the real player, medicine and throw key. For every thing it can hold:
# the fingers touch it and nothing goes through (the hand's skin inside the thing, the thing under its skin), at every moment looked at;
# how much of the view's height hand and thing take; the middle of the view stays clear. It gives way to a view with its own hands and to the
# pause, goes away with a given-up bandage, and there are never two left hands.
#   godot --headless --path godot --fixed-fps 60 -s res://test/fp_second_hand_test.gd
# Prints the numbers, then "FP SECOND HAND OK" (exit 0) or "FP SECOND HAND FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Grips := preload("res://tools/left_hand_grips.gd")
const LeftHand := preload("res://scripts/fp_left_hand.gd")
const USED := {"bandage": [0.4, 0.9, 1.4], "dressing": [0.6, 1.6, 2.2], "splint": [0.5, 1.2, 1.5], "vodka": [0.5, 1.2, 1.8, 2.4]}   # seconds looked at
const THROWN := ["stone", "sausage", "bottle", "tin_can"]
const INSIDE := 0.0015           # metres the skin may be inside a thing, or a thing under the skin
const TOUCH := 0.003             # a finger this near holds it
const MAX_HEIGHT := {"": 0.33, "bottle": 0.46, "splint": 0.42, "vodka": 0.36}   # share of the view's height
const CLEAR := 0.1               # nothing nearer to the crosshair than this share of the height

var _fails: Array[String] = []
var _gs: Node
var _player: Node3D
var _arms: Node3D
var _hand: LeftHand
var _solids := {}
var _deep := {}

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok and not why in _fails:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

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
	_player = PlayerScene.instantiate() as Node3D
	place.add_child(_player)
	await _frames(40)
	_arms = _player.get("_hands")
	_hand = _arms.get("_left")
	var health := _player.get_node("Health")
	var throwing: Throwing = _player.get_node("Throwing")
	_check(not _hand.visible, "a hand before anything was held")
	for id: String in USED:
		_put_in_bag(id)
		_check(health.start_use(id), "cannot use %s" % id)
		var at := 0.0
		for t: float in USED[id]:
			await _frames(roundi((t - at) * 60.0))
			at = t
			_look(id, "%.1f s" % t, _arms.get("_medicine"))
		health.cancel_use()
		await _frames(2)
		_check(_hand.visible and _arms.get("_medicine") == null, "%s: the hand should be going down" % id)
		await _frames(40)
		_check(not _hand.visible and _hand.find_children("Medicine", "", true, false).is_empty(), "%s stays after it was given up" % id)
	for id: String in THROWN:
		_put_in_bag(id)
		_gs.state["throwKind"] = id
		Input.action_press("throw")
		await _frames(20)
		_look(id, "held", throwing._hand_of(id))
		await _frames(70)
		_look(id, "drawn", throwing._hand_of(id))
		Input.action_release("throw")
		await _frames(50)
		_check(not _hand.visible, "%s: the hand stays after the throw" % id)

	# thrown from the left, it still lands on the line you look along, as far as before
	var eye := Camera3D.new()
	place.add_child(eye)
	eye.position = Vector3(0.0, 1.62, 0.0)
	for id: String in THROWN:
		for far: float in [5.0, 10.0, 15.0]:
			var s := Throwing.spec(id)
			var body := Throwing.launch(eye, [] as Array[RID], inverse_lerp(float(s["minRange"]), float(s["maxRange"]), far), 0.0, id)
			var from: Vector3 = body.get_meta("start")
			var v := body.velocity
			var g := float(s["gravity"])
			var land := from + v * ((v.y + sqrt(v.y * v.y + 2.0 * g * from.y)) / g)
			_check(from.x < -0.1 and absf(land.x) < 0.05 and absf(-land.z - far - float(s["spawnForward"])) < 0.05, "%s thrown %.0f m: from %s it lands at %s" % [id, far, from, land])
			body.free()

	# someone else's hands: a station or cuffs (player.show_arms), the pause
	_put_in_bag("stone")
	Input.action_press("throw")
	await _frames(20)
	var stone := throwing._hand_of("stone")
	_player.call("show_arms", false)
	await _frames(2)
	_check(not _hand.is_visible_in_tree() and not stone.visible, "the hand or the stone shows over a station's own hands")
	_player.call("show_arms", true)
	await _frames(2)
	_check(_hand.is_visible_in_tree() and stone.visible, "the hand does not come back")
	paused = true
	await _frames(2)
	_check(not _hand.visible and not stone.visible, "the hand shows in the pause")
	paused = false
	await _frames(2)
	# a bandage goes on under a throw, and has the hand again after it
	Input.action_release("throw")
	await _frames(60)
	_put_in_bag("bandage")
	_gs.bag_add("stone")
	health.start_use("bandage")
	await _frames(10)
	Input.action_press("throw")
	await _frames(10)
	_check(_hand.item == "stone" and not (_arms.get("_medicine") as Node3D).visible, "the throw does not get the hand")
	throwing.cancel()
	await _frames(10)
	_check(_hand.item == "bandage" and (_arms.get("_medicine") as Node3D).visible, "the bandage does not come back")
	Input.action_release("throw")
	_arms.call("push_door")
	await _frames(3)
	_check(bool(_arms.get("_pose").get("hide_left")), "two left hands: one pushes a door, one holds the bandage")

	if _fails.is_empty():
		print("FP SECOND HAND OK")
	for f in _fails:
		print("FP SECOND HAND FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _put_in_bag(id: String) -> void:
	_gs.state["bag"].clear()
	_gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	_gs.bag_add(id)

# Everything measured from where the drawn mesh really is.
func _look(id: String, when: String, thing: MeshInstance3D) -> void:
	if thing == null or not thing.visible or not _hand.visible or _hand.item != id:
		return _check(false, "%s, %s: not in the hand" % [id, when])
	if _hand.get("_new") != null and id == "bandage":   # HANDS.model "new": another hand holds it, fp_hands_new_test.gd measures that one
		return
	if not _solids.has(id):
		_solids[id] = Grips.Solid.new(id, thing.mesh)
		var out: float = _solids[id].off_mesh(thing.mesh)
		_check(out < 0.003, "%s: the mesh is %.1f mm outside the shape it is measured by" % [id, out * 1000.0])
	var solid: Grips.Solid = _solids[id]
	var sk := _hand.skeleton()
	var frame := sk.global_transform * _hand.hand_frame()
	var inv := thing.global_transform.affine_inverse() * frame
	var size := thing.global_basis.get_scale().x
	var skin := Grips.skin(_hand)
	var deepest := 1e9
	var holding := {}
	var eyes := (_player.get("_camera") as Node3D).global_transform.affine_inverse()
	var half := tan(deg_to_rad((_player.get("_hands_cam") as Camera3D).fov) * 0.5)
	var top := -1.0
	var middle := 9.0
	for part: String in skin:
		var near := 1e9
		for p: Vector3 in skin[part]:
			near = minf(near, solid.off(inv * p) * size)
			var q := eyes * frame * p
			if q.z < -0.02:
				top = maxf(top, q.y / -q.z / half)
				middle = minf(middle, Vector2(q.x, q.y).length() / -q.z / half * 0.5)
		deepest = minf(deepest, near)
		if near < TOUCH and not part in ["palm", "wrist"]:
			holding[part.left(-1)] = true
	var into := _into_hand(id, thing, frame)
	for v in thing.mesh.get_faces():
		var q := eyes * thing.global_transform * v
		if q.z < -0.02:
			top = maxf(top, q.y / -q.z / half)
			middle = minf(middle, Vector2(q.x, q.y).length() / -q.z / half * 0.5)
	var share := (top + 1.0) * 0.5
	print("SECOND HAND %-9s %-6s skin to thing %.1f mm, thing under the skin %.1f mm, %d fingers on it, %.0f%% of the height, %.0f%% from the crosshair" % [
		id, when, deepest * 1000.0, into * 1000.0, holding.size(), share * 100.0, middle * 100.0])
	_check(deepest > -INSIDE, "%s, %s: the skin is %.1f mm inside it" % [id, when, -deepest * 1000.0])
	_check(into < INSIDE, "%s, %s: it is %.1f mm under the skin" % [id, when, into * 1000.0])
	_check(holding.size() >= 3, "%s, %s: only %d fingers hold it" % [id, when, holding.size()])
	_check(share < float(MAX_HEIGHT.get(id, MAX_HEIGHT[""])), "%s, %s: %.0f%% of the view's height" % [id, when, share * 100.0])
	_check(middle > CLEAR, "%s, %s: %.0f%% from the crosshair" % [id, when, middle * 100.0])

# How deep the thing's surface is under the hand's skin. The thing and the closed hand move as one, so it is worked out once per thing.
func _into_hand(id: String, thing: MeshInstance3D, frame: Transform3D) -> float:
	var to_hand := frame.affine_inverse() * thing.global_transform
	if _deep.has(id):
		_check(to_hand.is_equal_approx(_deep[id][1]), "%s slides in the hand" % id)
		return _deep[id][0]
	_deep[id] = [Grips.under_skin(_hand, Grips.surface(thing.mesh, to_hand)), to_hand]
	return _deep[id][0]
