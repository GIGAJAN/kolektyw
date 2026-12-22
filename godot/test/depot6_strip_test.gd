# Headless test of depot 6 stage 6c part B2 (#507, scripts/depot6/depot6_strip.gd): canteen + baths and the material store.
#   godot --headless --path godot -s res://test/depot6_strip_test.gd
# Checks: the player WALKS in from outside through the canteen door to the serving hatch, through the kitchen door into the
# kitchen and through the bath door into the bath; through the store door to the foot of the stairs, up them onto the mezzanine
# (standing) and, from the store, through the door into the issue room; the hatch and issue window are real gaps (a ray at eye
# height passes, the wall beside blocks); no prop collider stands in a keep-out; at most 10 % of the props were dropped.
# Prints "DEPOT6 STRIP OK" (exit 0) or "DEPOT6 STRIP FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 240000

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _face(d: Vector2) -> void:
	_player.rotation.y = atan2(-d.x, -d.y)

# Puts the player at `from` facing `to`, holds W until it is past `to` (or time runs out). Returns where it ended.
func _walk(from: Vector3, to: Vector3, seconds: float) -> Vector3:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_face(Vector2(to.x - from.x, to.z - from.z))
	await _ticks(3)
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

# Walks from a to b (y 0 unless given) and checks it got there (97 % of the way) at floor height y.
func _reach(what: String, a: Vector3, b: Vector3, y := 0.0) -> void:
	var p: Vector3 = await _walk(a, b, 8.0)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var prog := Vector2(p.x - a.x, p.z - a.z).dot(d) / d.length_squared()
	_check(prog >= 0.97 and absf(p.y - y) < 0.25, "%s: got %.0f%% of the way, ended (%.2f, %.2f, %.2f)" % [what, 100.0 * prog, p.x, p.y, p.z])

func _ray_open(from: Vector3, to: Vector3) -> bool:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to)).is_empty()

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var st: Dictionary = _builder.strip
	_check(not st.is_empty(), "Depot6Strip.build gave nothing")
	_check(int(st.get("lamperia_quads", 0)) > 30, "too few lamperia / tile quads: %s" % st.get("lamperia_quads"))
	_check(int(st.get("floor_quads", 0)) == 2, "floor quads %s, wanted 2" % st.get("floor_quads"))
	_check((st.get("doors", []) as Array).size() >= 2, "the two outer doors were not found: %s" % (st.get("doors", []) as Array).size())
	_test_props(st)
	_test_gaps()
	# canteen: in from the west door, to the hatch, into the kitchen, into the bath
	await _reach("canteen door to hatch", Vector3(16.5, 0.0, 68.5), Vector3(20.8, 0.0, 68.6))
	await _reach("kitchen door", Vector3(23.7, 0.0, 68.6), Vector3(23.7, 0.0, 71.0))
	await _reach("bath door", Vector3(22.0, 0.0, 65.0), Vector3(22.0, 0.0, 62.4))
	# store: door, aisle, foot of the stairs, up the stairs, then the issue room
	await _reach("store door to the aisle", Vector3(16.5, 0.0, 86.5), Vector3(21.4, 0.0, 86.5))
	await _reach("aisle to the stairs foot", Vector3(21.4, 0.0, 86.5), Vector3(21.4, 0.0, 92.6))
	await _reach("stairs foot to the mezzanine", Vector3(19.4, 0.0, 93.0), Vector3(19.4, 3.0, 87.0), 3.0)
	_check(not bool(_player.get("_crouched")), "the player is crouched on the mezzanine")
	await _reach("mezzanine landing", Vector3(19.4, 3.0, 87.0), Vector3(22.4, 3.0, 86.5), 3.0)
	await _reach("issue room door", Vector3(23.9, 0.0, 92.5), Vector3(23.9, 0.0, 95.8))
	_finish()

# No prop collider (floor 0 or the mezzanine) stands in a keep-out of its floor; at most 10 % dropped.
func _test_props(st: Dictionary) -> void:
	var placed := int(st["props_placed"])
	var dropped: Array = st["props_dropped"]
	print("strip props: %d placed, %d dropped %s" % [placed, dropped.size(), dropped])
	_check(placed > 40, "too few props placed: %d" % placed)
	_check(float(dropped.size()) <= 0.1 * float(placed + dropped.size()), "more than 10 %% of the props dropped: %s" % [dropped])
	for e in st["colliders"]:
		var bb: AABB = e[1]
		var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(-0.002)
		for list in [st["keep_hard"], st["keep_soft"]]:
			for k in list:
				if int(k[0]) == int(e[0]) and (k[1] as Rect2).intersects(r):
					_fails.append("a collider at (%.2f, %.2f) floor %d stands in the keep-out %s" % [bb.position.x, bb.position.z, int(e[0]), k[1]])
	_check((st["colliders"] as Array).size() > 30, "too few prop colliders: %d" % (st["colliders"] as Array).size())

# The hatch and the issue window are open at eye height (1.3 m) and the wall beside them is closed.
func _test_gaps() -> void:
	# the counter on the sill is a collider at 0.9..0.95: shoot above it (1.3) through the gap, and through the wall beside it
	_check(_ray_open(Vector3(20.8, 1.3, 68.0), Vector3(20.8, 1.3, 70.3)), "serving hatch is closed")
	_check(not _ray_open(Vector3(19.2, 1.3, 68.0), Vector3(19.2, 1.3, 70.3)), "the kitchen wall beside the hatch is open")
	_check(_ray_open(Vector3(21.8, 1.3, 93.0), Vector3(21.8, 1.3, 95.2)), "issue window is closed")
	_check(not _ray_open(Vector3(20.2, 1.3, 93.0), Vector3(20.2, 1.3, 95.2)), "the wall beside the issue window is open")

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
