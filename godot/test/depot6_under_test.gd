# Headless test of the corridors under the works (#1164, scripts/depot6/depot6_under.gd): the player walks from the old tunnel under the
# halls to the warehouse and to the office, up the office stairwell to the top floor and down again; the ground over the corridors is
# whole; he fits into every niche and a man in the corridor does not see him there; the annex cellar door opens only from the corridor.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_under_test.gd
extends SceneTree

const TIMEOUT_MS := 280000
const Y := -2.45
const TO_MAG := [Vector2(-42.8, 70), Vector2(-42.8, 94), Vector2(-52, 94), Vector2(-52, 104.5), Vector2(-71.5, 104.5), Vector2(-71.5, 112), Vector2(-77.3, 112), Vector2(-77.3, 113.8), Vector2(-69.6, 113.8)]
const TO_OFFICE := [Vector2(-60, 104.5), Vector2(-63.3, 104.5), Vector2(-63.3, 146.8), Vector2(-91.8, 146.8), Vector2(-91.8, 149.6), Vector2(-89.9, 151.2), Vector2(-85.6, 151.2), Vector2(-85.5, 148.9), Vector2(-89.9, 148.9)]
const UP := [Vector2(-89.9, 151.2), Vector2(-85.3, 151.2), Vector2(-85.3, 148.9), Vector2(-89.9, 148.9)]  # one storey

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
	for i in 4:
		await physics_frame
	_p = _map.get_node("Player")
	await _put(-42.8, Y, 69)
	await _go("halls to the warehouse", TO_MAG, 0.0)
	await _put(-59, Y, 104.5)
	await _go("to the office", TO_OFFICE, 0.0)
	await _go("office, first floor", UP, 3.3)
	await _go("office, second floor", UP, 6.6)
	var down := UP.duplicate()
	down.reverse()
	await _go("office, down to the first floor", down, 3.3)
	await _go("office, down to the ground floor", down, 0.0)
	await _go("office, down to the cellar", down, -2.5)
	await _niches()
	await _door()
	_ground()
	_seen()
	print("DEPOT6 UNDER OK" if _fails.is_empty() else "DEPOT6 UNDER FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _ray(a: Vector3, b: Vector3, skip := true) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	if skip:
		q.exclude = [_p.get_rid()]
	return root.get_world_3d().direct_space_state.intersect_ray(q)

func _niches() -> void:
	for n: Dictionary in Depot6Under.data()["niches"]:
		var r := Depot6Under.r2(n["rect"])
		var c := r.get_center()
		var host := Rect2()
		for q: Rect2 in Depot6Under.rects("rooms"):
			if q.grow(0.01).intersects(r):
				host = q
		var mid := host.get_center()
		var along_z := host.size.y > host.size.x
		var mouth := Vector2(mid.x, c.y) if along_z else Vector2(c.x, mid.y)
		await _put(mouth.x, Y, mouth.y)
		var into := (c - mouth).normalized()
		_p.rotation.y = atan2(-into.x, -into.y)
		Input.action_press("move_forward")
		for i in 90:
			await physics_frame
		Input.action_release("move_forward")
		await physics_frame
		var at := Vector2(_p.global_position.x, _p.global_position.z)
		_check(r.grow(-0.3).has_point(at), "%s: the player does not fit in, stands at %s" % [n["id"], at])
		var side := Vector2(into.y, into.x).abs()
		for s: float in [-1.0, 1.0]:
			for off: float in [3.0, 6.0, 10.0]:  # somebody in the middle of the corridor
				var eye := mouth + side * s * off
				for w: float in [-0.3, 0.0, 0.3]:
					var body := at + side * w
					_check(not _ray(Vector3(eye.x, -0.9, eye.y), Vector3(body.x, -1.2, body.y)).is_empty(), "%s: seen from %.0f m" % [n["id"], off])

func _door() -> void:
	var d := _map.find_child("CellarDoor", true, false) as SwingDoor
	_check(d != null and not d.is_open(), "the cellar door is missing or open")
	if d == null:
		return
	await _put(-49.1, Y, 99.1)
	for i in 40:
		await physics_frame
	_check(d.interactable.prompt_text == "Zamknięte", "from the stairs the door says '%s'" % d.interactable.prompt_text)
	d.interactable.used.emit()
	await physics_frame
	_check(not d.is_open(), "the cellar door opens from the stairs")
	await _put(-52, Y, 97)
	await _go("into the short cut", [Vector2(-52, 99.1), Vector2(-50.6, 99.1)], -2.5)
	for i in 40:
		await physics_frame
	_check(d.interactable.prompt_text == "Otwórz drzwi", "from the corridor the door says '%s'" % d.interactable.prompt_text)
	d.interactable.used.emit()
	for i in 90:
		await physics_frame
	_check(d.is_open(), "the cellar door does not open from the corridor")
	d.interactable.used.emit()
	await physics_frame
	_check(d.is_open(), "the open cellar door can be shut again")
	await _go("through the short cut", [Vector2(-49.2, 99.1), Vector2(-44.2, 99.1)], 0.0)

# What you SEE overhead: an undrawn underside is not in the colliders (the first build had none).
func _seen() -> void:
	var tris := PackedVector3Array()
	for m: MeshInstance3D in _map.zone_nodes["worksTunnel"].find_children("*", "MeshInstance3D", true, false):
		var f := m.mesh.get_faces()
		for i in f.size():
			f[i] = m.global_transform * f[i]
		tris.append_array(f)
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(tris)
	for r: Rect2 in Depot6Under.space():
		var c := r.get_center()
		if Depot6Under.rects("open").any(func(o: Rect2) -> bool: return o.has_point(c)):
			continue
		var hit := mesh.intersect_ray(Vector3(c.x, -1.0, c.y), Vector3.UP)
		_check(not hit.is_empty() and hit["normal"].y < -0.9, "no ceiling to see over %s" % c)

# Out of doors the ground over a corridor is whole; under the floor of the corridor there is a floor.
func _ground() -> void:
	for r: Rect2 in Depot6Under.space():
		var c := r.get_center()
		if Depot6Under.rects("open").any(func(o: Rect2) -> bool: return o.has_point(c)):
			continue
		var up := _ray(Vector3(c.x, -1.5, c.y), Vector3(c.x, 1.0, c.y))
		_check(not up.is_empty() and up["position"].y < -0.28 and up["position"].y > -0.52, "no ceiling over %s" % c)
		var top := _ray(Vector3(c.x, 0.2, c.y), Vector3(c.x, -1.0, c.y))
		_check(not top.is_empty() and absf(top["position"].y) < 0.12, "a hole in the ground over %s" % c)
		var low := _ray(Vector3(c.x, -1.5, c.y), Vector3(c.x, -4.0, c.y))
		_check(not low.is_empty() and absf(low["position"].y + 2.5) < 0.02, "no floor in %s" % c)

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 > TIMEOUT_MS:
		print("DEPOT6 UNDER FAIL: timed out ", _fails)
		quit(1)
	return false
