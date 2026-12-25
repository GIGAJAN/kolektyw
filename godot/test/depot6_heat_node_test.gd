# Headless test of the old heat node in the bushes (#1103, scripts/depot6/depot6_heat_node.gd, data/depot6/heat_node.json):
#  - a man standing goes in at the west door, a man crouching through the hole in the east wall; no door leaf closes the doorway;
#  - upstairs the ways from the door to the stairs and to the hole are 0.9 m wide, the middle of the cellar is free;
#  - he walks from the door down into the cellar and back up; the slab over the cellar and the floor of the house carry him;
#  - the pipes run from the wall past the edge of the map (x 100); nothing solid stands on the footpath (z 89.2);
#  - triangles and bushes within budget, no lights, no loot.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_heat_node_test.gd
# Prints "DEPOT6 HEAT NODE OK" (exit 0) or "DEPOT6 HEAT NODE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TRIS := 16000        # everything but the bushes
const BUSH_TRIS := 4000
const STAND := 1.82        # the player's body (data/player.json): standing, crouching with the spare over his head
const CROUCH := 1.17
const RADIUS := 0.35

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _tested := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	_tested += 1
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Is there room for a body of this height with its feet at p?
func _room(p: Vector3, height: float, radius := RADIUS) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, height * 0.5 + 0.03, 0))
	q.exclude = [_player.get_rid()]
	return _space.intersect_shape(q, 1).is_empty()

func _ground(x: float, z: float, from: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 6.0, z))
	q.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF

func _lane(a: Vector2, b: Vector2, y: float, height: float, what: String) -> void:
	for i in 21:
		var p := a.lerp(b, i / 20.0)
		_check(_room(Vector3(p.x, y, p.y), height), "%s blocked at %s" % [what, p])

func _walk(points: Array) -> Vector3:
	for to: Vector2 in points:
		for i in 420:
			var d := to - Vector2(_player.global_position.x, _player.global_position.z)
			if d.length() < 0.12:
				break
			_player.rotation.y = atan2(-d.x, -d.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

func _run() -> void:
	_builder = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var d := GameData.load_data("depot6/heat_node")
	_test_ways()
	_test_floors()
	_test_outside(d)
	_test_budget()
	await _test_walk()
	print("heat node: %d checks" % _tested)
	if _fails.is_empty():
		print("DEPOT6 HEAT NODE OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 HEAT NODE FAIL: %s" % f)
		quit(1)

func _test_ways() -> void:
	_check(not _builder.swing_doors.doors.any(func(o: Object) -> bool: return Rect2(90, 79.5, 8, 6.5).has_point(Vector2(o.global_position.x, o.global_position.z))), "a door leaf hangs in the heat node")
	_lane(Vector2(89.3, 88.6), Vector2(89.3, 82.5), 0.0, STAND, "the trodden path")
	_lane(Vector2(89.3, 82.5), Vector2(91.4, 82.5), 0.0, STAND, "the west door")
	_lane(Vector2(91.4, 82.5), Vector2(91.4, 84.4), 0.0, STAND, "the way to the stairs")
	_lane(Vector2(91.4, 82.6), Vector2(95.9, 83.2), 0.0, STAND, "the way along the room")
	_lane(Vector2(95.9, 83.2), Vector2(96.2, 83.45), 0.0, STAND, "the way past the dead node")
	_lane(Vector2(96.2, 83.45), Vector2(96.55, 84.0), 0.0, STAND, "the way past the dead node")
	_lane(Vector2(96.4, 84.4), Vector2(98.4, 84.4), 0.0, CROUCH + 0.12, "the hole in the east wall")
	_lane(Vector2(98.4, 84.4), Vector2(98.4, 89.2), 0.0, STAND, "the way from the hole to the graveyard")
	_check(not _room(Vector3(97.3, 0.0, 84.4), STAND), "one can stand up in the hole: it should be low")
	for x in 6:
		for z in 6:
			_check(_room(Vector3(96.5 + 0.35 * x, -2.5, 82.0 + 0.3 * z), STAND, 0.2) or x > 4, "the middle of the cellar is blocked at %d %d" % [x, z])

# Nobody falls through: a ray every 0.2 m over the slab outside and over the cellar inside the house.
func _test_floors() -> void:
	for i in 22:
		for k in 24:
			var x := 95.4 + 0.2 * i
			var z := 80.45 + 0.19 * k
			if x < 96.0 and z > 83.7 or x > 97.0 and x < 97.6:  # the stairwell; the wall
				continue
			var y := _ground(x, z, 0.4)
			_check(y > -0.05 and y < 0.41, "no floor over the cellar at %.2f %.2f: %.2f" % [x, z, y])
			_check(_builder.cells.is_on(_builder.cells.get_cell("wezel"), x, z), "the cellar is not drawn for a player at %.2f %.2f" % [x, z])
	_check(absf(_ground(97.6, 82.0, -0.6) + 2.5) < 0.06, "the cellar floor is at %.2f" % _ground(97.6, 82.0, -0.6))

func _test_outside(d: Dictionary) -> void:
	var far := -INF
	var near := INF
	for m in _pieces():
		if String(m["piece"]) == "mains":
			var bb: AABB = m["layer"]["bounds"]
			far = maxf(far, (m["pos"] as Vector3).x + bb.end.x)
			near = minf(near, (m["pos"] as Vector3).x + bb.position.x)
	_check(near < 97.51 and far > 106.5, "the pipes run from x %.2f to %.2f" % [near, far])
	for x in range(80, 100):
		_check(_room(Vector3(x, 0.05, 89.2), STAND), "something stands on the footpath at x %d" % x)
	for q: Array in d["solids_outside"]:
		_check(float(q[5]) < 88.4, "a solid too near the footpath: %s" % [q])

func _pieces() -> Array:
	return (_builder.zones["heatNode"] as Depot6Zone).shapes

func _test_budget() -> void:
	var tris := 0
	var bushes := 0
	var lights := 0
	for n: Node3D in [_builder.zone_nodes["heatNode"], _builder.cells.get_cell("wezel")["interior"]]:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			if mi.name == "HeatNodeBushes":
				bushes += int(mi.get_meta("tris"))
			else:
				tris += int(mi.get_meta("tris", 0))
		lights += n.find_children("*", "Light3D", true, false).size()
	_check(tris > 5000 and tris <= TRIS, "%d triangles (at most %d)" % [tris, TRIS])
	_check(bushes > 500 and bushes <= BUSH_TRIS, "%d triangles of bushes (at most %d)" % [bushes, BUSH_TRIS])
	_check(lights == 0, "%d lights: his lamp is out" % lights)
	print("heat node: %d triangles, bushes %d" % [tris, bushes])

func _test_walk() -> void:
	_player.global_position = Vector3(89.4, 0.05, 82.5)
	_player.velocity = Vector3.ZERO
	await _ticks(5)
	var down := await _walk([Vector2(91.3, 82.5), Vector2(91.35, 84.4), Vector2(96.4, 84.4), Vector2(97.6, 82.6)])
	_check(absf(down.y + 2.5) < 0.1 and Vector2(down.x, down.z).distance_to(Vector2(97.6, 82.6)) < 0.4, "the walk down ended at %s" % down)
	var up := await _walk([Vector2(96.4, 84.4), Vector2(91.35, 84.4), Vector2(91.3, 82.5), Vector2(89.4, 82.5)])
	_check(absf(up.y) < 0.15 and up.x < 89.7, "the walk back up ended at %s" % up)
