# Headless test of the walkable hall roof of depot 6 (scripts/depot6/depot6_roof_walk.gd).
#   godot --headless --path godot -s res://test/depot6_roof_walk_test.gd --fixed-fps 60
# Checks: the solid roof lies exactly where the drawn one does, with no hole; every glazed face is shut; you can aim at every
# ladder from its foot and from its top. Then a real player climbs drHal from the annex roof to the ridge, crosses all the teeth
# to the south end by the short ladders, walks to both side ends of a tooth, and climbs back to the annex roof.
# The open skylights (#612): the player climbs the old ladder to each crane walkway, walks onto the landing, climbs out through the skylight, crosses the
# roof between the two, and climbs back in; next to them the glass stays shut.
# Prints "DEPOT6 ROOF WALK OK" (exit 0) or "DEPOT6 ROOF WALK FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RIDGE := 12.5
const X := -60.0
const HATCHES := [[-85.8, 50.889], [-85.8, 73.2]]  # x, glazing line

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D
var _player: CharacterBody3D

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [_player.get_rid()]))

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await _frames(5)
	_player = get_first_node_in_group("player") as CharacterBody3D
	_space = b.get_world_3d().direct_space_state
	for g in b.find_children("*", "GuardPatrol", true, false):
		g.queue_free()  # nobody comes to look while we walk
	await _frames(2)
	var strips: Array = b.get("info")["group_roofs"]
	var ladders: Array = b.get("info")["roof_ladders"]
	_surface(strips, b.get("cfg"))
	_check(ladders.size() == 12, "expected 12 roof ladders, have %d" % ladders.size())
	await _walk_over(b, ladders)
	await _hatches(b)
	for f in _fails:
		print("DEPOT6 ROOF WALK FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 ROOF WALK OK")
	quit(0 if _fails.is_empty() else 1)

func _surface(strips: Array, cfg: Dictionary) -> void:
	var bad := 0
	var n := 0
	for r in strips:
		var tt := Depot6Roofs.teeth(float(r["z1"]) - float(r["z0"]), cfg, 5.6)
		for i in int(tt["n"]):
			var za: float = float(r["z0"]) + i * float(tt["pitch"])
			var zb: float = za + float(tt["pitch"])
			var x: float = float(r["x0"]) + 0.1
			while x < float(r["x1"]):
				for f in [0.05, 0.3, 0.6, 0.95]:
					var z: float = lerpf(za, zb, f)
					var want: float = 10.25 + 2.25 * f
					var hit := _ray(Vector3(x, 14.0, z), Vector3(x, 8.0, z))
					n += 1
					if hit.is_empty() or absf((hit["position"] as Vector3).y - want) > 0.03:
						bad += 1
				if not HATCHES.any(func(q: Array) -> bool: return absf(q[1] - zb) < 0.01 and absf(q[0] - x) < 0.6):
					_check(not _ray(Vector3(x, 11.5, zb + 0.5), Vector3(x, 11.5, zb - 0.5)).is_empty(), "the glass at x %.1f z %.1f lets you through" % [x, zb])
				x += 1.0
	_check(bad == 0, "%d of %d roof points are not where the drawn roof is" % [bad, n])

func _aim(at: Vector3) -> Object:
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var to := at - cam.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(2)
	return _player.get_node("Interactor").call("_find_target")

func _climb(l: Node3D, key: String, what: String) -> void:
	var up := key == "move_forward"
	var base: Vector3 = l.get("base")
	var rungs := base + (l.get("face") as Vector3) * 0.35
	var top := float(l.get("top_y"))
	var seen: Object = await _aim(Vector3(rungs.x, base.y + 1.2 if up else top + 0.5, rungs.z))
	_check(seen == l.get_node("ClimbSpot"), "%s: the ladder cannot be aimed at (%s)" % [what, seen])
	_player.call("start_climb", l)
	Input.action_press(key)
	for i in 900:
		await physics_frame
		if not _player.get("ladder_active"):
			break
	Input.action_release(key)
	await _frames(15)
	var want: Vector3 = l.get("exit") if up else base
	_check(_player.global_position.distance_to(want) < 0.35, "%s: ended at %s, wanted %s" % [what, _player.global_position, want])

func _walk(to: Vector2, what: String, lowest := 10.2) -> void:
	var from := _player.global_position
	var d := to - Vector2(from.x, from.z)
	_player.rotation.y = atan2(-d.x, -d.y)
	Input.action_press("move_forward")
	for i in 1200:
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d.normalized()) >= d.length():
			break
	Input.action_release("move_forward")
	await _frames(15)
	var e := _player.global_position
	_check(Vector2(e.x, e.z).distance_to(to) < 0.6 and e.y > lowest, "%s: ended at %s, wanted %s" % [what, e, to])

func _walk_over(b: Node3D, ladders: Array) -> void:
	var up: Node3D = null
	for n in b.find_children("*", "Node3D", true, false):
		if n is Ladder and absf((n.get("base") as Vector3).y - 6.25) < 0.01 and absf(float(n.get("top_y")) - RIDGE) < 0.01:
			up = n
	_check(up != null, "drHal does not go from the annex roof to the ridge")
	if up == null:
		return
	_player.global_position = Vector3(X, 6.3, 96.6)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	await _climb(up, "move_forward", "drHal up")
	await _walk(Vector2(-86.5, 92.0), "to the west end")
	await _walk(Vector2(-43.5, 92.0), "to the east end")
	await _walk(Vector2(X, 91.0), "back to the ladders")
	var row := ladders.duplicate()
	row.reverse()  # from north to south
	for l in row:
		var at: Vector3 = l["base"]
		await _walk(Vector2(X, at.z - 0.1), "right up to the glass, down the slope to z %.1f" % at.z)
		await _climb(l["node"], "move_forward", "roof ladder up at z %.1f" % at.z)
	await _walk(Vector2(X, 24.0), "to the south end")
	for l in ladders:
		var ex: Vector3 = l["exit"]
		await _walk(Vector2(X, ex.z), "up the slope to z %.1f" % ex.z)
		await _climb(l["node"], "move_back", "roof ladder down at z %.1f" % ex.z)
	await _walk(Vector2(X, 94.6), "back to drHal")
	await _climb(up, "move_back", "drHal down")

# In at the wagon hall's crane walkway, out on the roof, over to the loco hall's skylight and down to its walkway, and back.
func _hatches(b: Node3D) -> void:
	for q: Array in HATCHES:
		var at := Vector3(q[0], 11.4, q[1])
		_check(_ray(at + Vector3(0, 0, 0.4), at - Vector3(0, 0, 0.4)).is_empty(), "the skylight at z %.1f is shut" % q[1])
		for dx: float in [-0.7, 0.7]:
			_check(not _ray(at + Vector3(dx, 0, 0.4), at + Vector3(dx, 0, -0.4)).is_empty(), "the pane next to the skylight at z %.1f is open too" % q[1])
	var nodes := {}  # ladder id -> its node
	var data := {}
	for l: Dictionary in b.get("levels")["ladders"]:
		data[l["id"]] = l
		for n in b.find_children("*", "Node3D", true, false):
			if n is Ladder and (n.get("base") as Vector3).distance_to(l["base"]) < 0.01:
				nodes[l["id"]] = n
	for w: Array in [["drWag", "drSwW"], ["drLok", "drSwL"]]:  # the ladder up to the crane walkway, the ladder to the skylight
		if not nodes.has(w[0]) or not nodes.has(w[1]):
			_check(false, "no ladder %s or %s" % w)
			continue
		var what := String(w[1])
		var deck: Vector3 = data[w[0]]["exit"]
		var foot: Vector3 = data[what]["base"]
		var ex: Vector3 = data[what]["exit"]
		_player.global_position = data[w[0]]["base"]
		_player.velocity = Vector3.ZERO
		await _frames(5)
		await _climb(nodes[w[0]], "move_forward", String(w[0]) + " up")
		await _walk(Vector2(ex.x, deck.z), what + ": along the crane walkway", deck.y - 0.1)
		await _walk(Vector2(foot.x, foot.z), what + ": onto the landing", foot.y - 0.1)
		await _climb(nodes[what], "move_forward", what + " up")
		await _walk(Vector2(ex.x, ex.z + 3.0), what + ": up the slope")
		await _walk(Vector2(X, ex.z + 3.0), what + ": along the roof to the ladder row")
		await _walk(Vector2(ex.x, ex.z + 3.0), what + ": back along the roof")
		await _walk(Vector2(ex.x, ex.z), what + ": down to the skylight")
		await _climb(nodes[what], "move_back", what + " down")
		await _walk(Vector2(ex.x, deck.z), what + ": back on the crane walkway", deck.y - 0.1)
		await _walk(Vector2(deck.x, deck.z), what + ": to the old ladder", deck.y - 0.1)
		await _climb(nodes[w[0]], "move_back", String(w[0]) + " down")
