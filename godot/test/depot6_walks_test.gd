# Headless test of the pipe walkways between the works buildings (#1165, scripts/depot6/depot6_walks.gd): the player walks from the stairs of
# the power station's control house along the walkway to the workshop annex and the compressor house, into the foundry, and over the
# yard into the boiler works; the ladders reach the decks; the hole in the foundry wall is cut out of the baked bricks too.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_walks_test.gd
extends SceneTree

const TIMEOUT_MS := 280000

var _fails: Array[String] = []
var _p: CharacterBody3D
var _map: Node3D
var _t0 := 0

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	Depot6Doors.start_open = true
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _go(what: String, pts: Array, y_end: float) -> void:
	for i in pts.size():
		var to: Vector2 = pts[i]
		Input.action_press("move_forward")
		var done := false
		for k in 1200:
			var at := Vector2(_p.global_position.x, _p.global_position.z)
			if at.distance_to(to) < 0.18:
				done = true
				break
			_p.rotation.y = atan2(at.x - to.x, at.y - to.y)
			await physics_frame
		Input.action_release("move_forward")
		if not done:
			_check(false, "%s: stuck at %s on the way to point %d %s" % [what, _p.global_position, i, to])
			return
	for k in 8:
		await physics_frame
	_check(absf(_p.global_position.y - y_end) < 0.12, "%s: ended at %s, wanted y %.2f" % [what, _p.global_position, y_end])

func _put(x: float, y: float, z: float) -> void:
	_p.global_position = Vector3(x, y, z)
	_p.velocity = Vector3.ZERO
	for i in 4:
		await physics_frame

func _run() -> void:
	_map = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_map)
	# Nobody on patrol: a guard who hears the runs by the coal cuffs the runner (held still, then sent off), and his dog is a 0.6 m
	# step up. Before they spawn, so their bodies never reach the physics.
	_map.guards.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 4:
		await physics_frame
	_p = _map.get_node("Player")
	await _put(-1.7, 5.3, 99.0)
	await _go("control house to the annex", [Vector2(-1.7, 101.3), Vector2(-49.8, 101.3), Vector2(-49.8, 103), Vector2(-51, 103)], 5.5)
	await _go("up to the annex roof", [Vector2(-51, 99.4)], 6.25)
	await _go("back and on to the compressor house", [Vector2(-51, 111)], 5.5)
	await _put(-24, 5.3, 101.3)
	await _go("into the foundry", [Vector2(-28.4, 101.3), Vector2(-28.4, 110.3)], 5.25)
	await _put(-23, 5.05, 84.2)
	await _go("over the yard into the boiler works", [Vector2(-13, 84.2)], 5.0)
	await _put(2.0, 1.45, 70.0)
	await _go("up the conveyor", [Vector2(2.0, 75.0)], 3.98)
	await _coal_yard()
	var want := {"drPomS": 5.25, "drPomP": 5.25, "drPomO": 5.25, "drPomK": 5.0, "drOdlP": 5.25, "drKotP": 5.0, "drKotPg": 7.0, "drPow": 5.5}
	for l: Dictionary in _map.levels["ladders"]:
		if want.has(l["id"]):
			_check(absf(float(l["top"]) - want[l["id"]]) < 0.01, "%s ends at %.2f" % [l["id"], l["top"]])
			want.erase(l["id"])
	_check(want.is_empty(), "ladders missing: %s" % [want.keys()])
	_hole()
	_old_windows()
	print("DEPOT6 WALKS OK" if _fails.is_empty() else "DEPOT6 WALKS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# The bunker of the coal yard (#1177) gives no way into or up the power station: from the top of the belt, the heap and the
# north wall a run with a jump ends outside its south wall (z = 76), and no higher than the belt's own end.
func _coal_yard() -> void:
	for q: Array in [["the top of the belt", Vector3(2.0, 4.05, 75.0)], ["the heap", Vector3(-2.0, 3.05, 72.0)], ["the east heap", Vector3(4.0, 3.05, 72.0)],
			["the north wall", Vector3(-1.5, 2.05, 73.85)], ["the north wall, east", Vector3(5.5, 2.05, 73.85)], ["the west end", Vector3(-3.85, 2.05, 73.5)]]:
		var health: Node = _p.health
		health.heal("legs", 100.0)
		await _put((q[1] as Vector3).x, (q[1] as Vector3).y, (q[1] as Vector3).z)
		_p.rotation.y = PI
		var top := 0.0
		var north := 0.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 180:
			if i % 30 == 0 or i % 30 == 5:  # a real press: player.gd takes a jump from the event, not from the action's state
				var key := InputEventKey.new()
				key.physical_keycode = KEY_SPACE
				key.pressed = i % 30 == 0
				Input.parse_input_event(key)
			await physics_frame
			top = maxf(top, _p.global_position.y)
			north = maxf(north, _p.global_position.z)
		for a: String in ["move_forward", "sprint", "jump"]:
			Input.action_release(a)
		for i in 40:
			await physics_frame
		print("coal yard, from %s: as far north as z %.2f, as high as %.2f" % [q[0], north, top])
		_check(north < 76.0 and top < (q[1] as Vector3).y + 1.5, "from %s you reach %s" % [q[0], _p.global_position])
	await _from_the_road()

# From the road, running at the dug end with jumps and ledge climbs (Space does both): the coal is too high to get up on.
func _from_the_road() -> void:
	for z: float in [71.5, 69.8, 73.2]:
		_p.health.heal("legs", 100.0)
		await _put(9.0, 0.05, z)
		_p.rotation.y = PI / 2.0
		var top := 0.0
		var west := 9.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 480:
			if i % 24 == 0 or i % 24 == 5:
				var key := InputEventKey.new()
				key.physical_keycode = KEY_SPACE
				key.pressed = i % 24 == 0
				Input.parse_input_event(key)
			await physics_frame
			west = minf(west, _p.global_position.x)
			if _p.is_on_floor() or _p._ledge.active:
				top = maxf(top, _p.global_position.y)
		for a: String in ["move_forward", "sprint", "jump"]:
			Input.action_release(a)
		for i in 60:
			await physics_frame
		top = maxf(top, _p.global_position.y)
		print("coal yard, from the road at z %.1f: as far west as x %.2f, stood as high as %.2f" % [z, west, top])
		_check(top < 0.5 and west < 7.7,  # 7.65 = right up against the coal
			 "from the road at z %.1f you get up to %.2f m, x %.2f" % [z, top, west])

# Nothing comes closer than 30 cm to a window of the old halls (those of the new buildings and the foundry: depot6_layout_test.gd).
func _old_windows() -> void:
	var d := Depot6Walks.data()
	var boxes := []
	for p: Dictionary in d["pipes"]:
		var r := float(p["r"])
		var a := Vector3(p["at"][0], p["a"][0], p["at"][1])
		var b := Vector3(p["at"][0], p["a"][1], p["at"][1])
		if p["axis"] == "x":
			a = Vector3(p["a"][0], p["at"][1], p["at"][0])
			b = Vector3(p["a"][1], p["at"][1], p["at"][0])
		elif p["axis"] == "z":
			a = Vector3(p["at"][0], p["at"][1], p["a"][0])
			b = Vector3(p["at"][0], p["at"][1], p["a"][1])
		boxes.append(AABB(a, b - a).grow(r))
	for c: Array in d["collars"]:
		boxes.append(AABB(Vector3(c[0], c[2], c[4]), Vector3(c[1] - c[0], c[3] - c[2], c[5] - c[4])))
	for l: Dictionary in _map.levels["slabs"]:
		if String(l["id"]) in ["pomG", "pomW", "pomK"]:
			var r: Rect2 = l["rect"]
			boxes.append(AABB(Vector3(r.position.x, float(l["h"]) - 0.3, r.position.y), Vector3(r.size.x, 1.3, r.size.y)))
	var seen := 0
	for r: Dictionary in Depot6Facade.records:
		if not String(r["id"]) in ["przybudowka", "kuznia", "socjal"]:
			continue
		for w: Dictionary in r["windows"]:
			seen += 1
			var z: bool = r["side"] in ["W", "E"]
			var pane := AABB(Vector3(r["c"], w["y0"], w["a0"]) if z else Vector3(w["a0"], w["y0"], r["c"]), Vector3(0, w["y1"] - w["y0"], w["a1"] - w["a0"]) if z else Vector3(w["a1"] - w["a0"], w["y1"] - w["y0"], 0))
			for b: AABB in boxes:
				_check(not b.grow(0.29).intersects(pane), "%s is too close to a window of %s %s" % [b, r["id"], r["side"]])
	_check(seen > 10, "only %d old windows seen" % seen)

# No drawn brick stands in the doorway, and the bricks beside it are still there.
func _hole() -> void:
	var tris := PackedVector3Array()
	for m: MeshInstance3D in _map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not (m.global_transform * m.mesh.get_aabb()).intersects(AABB(Vector3(-29.8, 5, 108.7), Vector3(3, 3, 0.8))) or String(_map.get_path_to(m)).begins_with("Doors"):
			continue
		var f := m.mesh.get_faces()
		for i in f.size():
			f[i] = m.global_transform * f[i]
		tris.append_array(f)
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(tris)
	for x: float in [-28.7, -28.4, -28.1]:
		for y: float in [5.5, 6.3, 7.0]:
			_check(mesh.intersect_segment(Vector3(x, y, 108.7), Vector3(x, y, 109.5)).is_empty(), "bricks in the foundry door at %.1f, %.1f" % [x, y])
	for q: Vector2 in [Vector2(-29.3, 6.3), Vector2(-27.5, 6.3), Vector2(-28.4, 7.8)]:
		_check(not mesh.intersect_segment(Vector3(q.x, q.y, 108.7), Vector3(q.x, q.y, 109.5)).is_empty(), "no bricks beside the foundry door at %s" % q)

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 > TIMEOUT_MS:
		print("DEPOT6 WALKS FAIL: timed out ", _fails)
		quit(1)
	return false
