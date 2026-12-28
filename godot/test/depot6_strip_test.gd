# Headless test of depot 6's strip (#507, scripts/depot6/depot6_strip.gd). The old canteen and material store are gone (#1163):
# what is left is the desk with the telephone, standing where the new canteen's kitchen will be, so only that is checked.
#   godot --headless --path godot -s res://test/depot6_strip_test.gd
# Checks: exactly that one prop is placed, none dropped, it stands against x 25.1 and it is solid; no prop collider in a keep-out.
# Prints "DEPOT6 STRIP OK" (exit 0) or "DEPOT6 STRIP FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 240000

var _fails: Array[String] = []
var _builder: Node3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	var st: Dictionary = _builder.strip
	_check(not st.is_empty(), "Depot6Strip.build gave nothing")
	_test_props(st)
	_finish()

# No prop collider (floor 0 or the mezzanine) stands in a keep-out of its floor; at most 10 % dropped.
func _test_props(st: Dictionary) -> void:
	var placed := int(st["props_placed"])
	var dropped: Array = st["props_dropped"]
	print("strip props: %d placed, %d dropped %s" % [placed, dropped.size(), dropped])
	_check(placed == 1 and dropped.is_empty(), "want the telephone desk alone: %d placed, dropped %s" % [placed, dropped])
	for e in st["colliders"]:
		var bb: AABB = e[1]
		var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(-0.002)
		for list in [st["keep_hard"], st["keep_soft"]]:
			for k in list:
				if int(k[0]) == int(e[0]) and (k[1] as Rect2).intersects(r):
					_fails.append("a collider at (%.2f, %.2f) floor %d stands in the keep-out %s" % [bb.position.x, bb.position.z, int(e[0]), k[1]])
	_check((st["colliders"] as Array).size() == 1, "the desk should have one collider: %d" % (st["colliders"] as Array).size())
	if (st["colliders"] as Array).size() == 1:
		var desk: AABB = st["colliders"][0][1]
		_check(absf(desk.end.x - 25.1) < 0.1 and absf(desk.get_center().z - 71.4) < 0.05, "the desk stands elsewhere: %s" % desk)

func _finish() -> void:
	var ms := Time.get_ticks_msec() - _started_ms
	if ms > TIMEOUT_MS:
		_fails.append("too slow: %d ms" % ms)
	if _fails.is_empty():
		print("DEPOT6 STRIP OK")
		quit(0)
	else:
		print("DEPOT6 STRIP FAIL: " + "; ".join(_fails))
		quit(1)
