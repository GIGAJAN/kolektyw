# Headless test (#1029): a thing that vanishes while the crosshair is on it (picked up, taken by the other player,
# taken out of the tree) leaves the Interactor's `aimed` at once; the real HUD logs no script error.
#   godot --headless --path godot -s res://test/pickup_hud_test.gd --fixed-fps 60
# Prints "PICKUP HUD OK" (exit 0) or "PICKUP HUD FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

class Errors extends Logger:
	var seen: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			seen.append("%s:%d %s" % [file, line, rationale if rationale != "" else code])

var _errors := Errors.new()
var _place: Node
var _player: Node3D
var _gs: Node
var _interactor: Node
var _label: Label

func _initialize() -> void:
	OS.add_logger(_errors)
	Fixture.register()
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "testBuilding"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/testBuilding.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

# Stands the player next to the floor piece, crosshair on it.
func _aim(piece: Node3D) -> Node:
	var it: Node = piece.get_child(piece.get_child_count() - 1)
	_player.global_position = piece.global_position + Vector3(0, 0.05, 1.0)
	_player.set("velocity", Vector3.ZERO)
	await _frames(20)
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var to := piece.global_position + Vector3(0, 0.15, 0) - cam.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(3)
	return it

# What must hold a few frames after the aimed thing is gone.
func _check_gone(what: String) -> bool:
	await _frames(3)
	if not _errors.seen.is_empty():
		return _fail("%s: script error %s" % [what, _errors.seen[0]])
	var left: Variant = _interactor.get("aimed")
	if typeof(left) != TYPE_NIL:
		return _fail("%s: the interactor still aims at %s" % [what, str(left)])
	if _label.visible:
		return _fail("%s: the prompt is still on screen: '%s'" % [what, _label.text])
	return true

func _run() -> void:
	await _frames(3)
	_player = get_first_node_in_group("player") as Node3D
	_interactor = _player.get_node("Interactor")
	_label = _player.get_node("InteractHud").get("_label")
	var pieces := _place.get_node("Pickups").get_children()

	# 1: my own E press, through the real interactor.
	var mine: Node3D = pieces[0]
	var it := await _aim(mine)
	if _interactor.get("aimed") != it or not _label.visible:
		_fail("not aiming at the first piece (%s)" % str(_interactor.get("aimed")))
		return
	Input.action_press("interact")
	await _frames(1)
	Input.action_release("interact")
	if not await _check_gone("picked up"):
		return
	var kg: float = _gs.bag_weight()
	if kg <= 0.0:
		_fail("E did not pick the piece up")
		return
	Input.action_press("interact")   # a second E on the empty spot
	await _frames(2)
	Input.action_release("interact")
	if not await _check_gone("second E") or not is_equal_approx(_gs.bag_weight(), kg):
		_fail("a second E changed the bag")
		return

	# 2: the other player takes it while I look (what net_loot.gd does to my floor).
	var theirs: Node3D = pieces[1]
	it = await _aim(theirs)
	if _interactor.get("aimed") != it:
		_fail("not aiming at the second piece (%s)" % str(_interactor.get("aimed")))
		return
	theirs.call("net_gone")
	if not await _check_gone("taken by the other player"):
		return

	# 3: out of the tree but not freed (a thing removed with its place).
	var third: Node3D = pieces[2]
	it = await _aim(third)
	if _interactor.get("aimed") != it:
		_fail("not aiming at the third piece (%s)" % str(_interactor.get("aimed")))
		return
	third.get_parent().remove_child(third)
	if _interactor.get("aimed") != null or it.get("is_aimed"):
		_fail("removed from the tree: still aimed")
		return
	if not await _check_gone("removed from the tree"):
		return
	third.free()

	DirAccess.remove_absolute("user://save.json")
	OS.remove_logger(_errors)
	print("PICKUP HUD OK (picked up, taken by the other player, removed from the tree: aim cleared, no script error)")
	quit(0)

func _fail(why: String) -> bool:
	print("PICKUP HUD FAIL: ", why)
	quit(1)
	return false
