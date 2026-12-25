# Headless test of the old heat node in the bushes (#1103, scripts/depot6/depot6_heat_node.gd, data/depot6/heat_node.json):
#  (what changes with the game day is in depot6_heat_traces_test.gd)
#  - the way in through the thicket (a gap at x 84.5, z 88, a bend, the clearing) is 0.9 m wide as far as the door, the cart and round the
#    fire place; no trunk or bench stands in it; the nav mesh leads from the gate to the door and the cellar;
#  - glass-block windows sit in the north and west wall, with holes and cracks; canopy, benches, barrel and pipe are solid;
#  - a man standing goes in at the west door, a man crouching through the hole in the east wall; no door leaf closes the doorway;
#  - upstairs the ways from the door to the stairs and to the hole are 0.9 m wide, the middle of the cellar is free;
#  - he walks from the footpath to the door, down into the cellar and back up; the slab over the cellar and the floor of the house carry him;
#  - the pipes run from the wall past the edge of the map (x 100); nothing solid stands on the footpath (z 89.2);
#  - triangles and thicket within budget, no lights, no loot.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_heat_node_test.gd
# Prints "DEPOT6 HEAT NODE OK" (exit 0) or "DEPOT6 HEAT NODE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TRIS := 20500        # everything but the bushes
const BUSH_TRIS := 14000  # the thicket
const STAND := 1.82        # the player's body (data/player.json): standing, crouching with the spare over his head
const CROUCH := 1.17
const RADIUS := 0.35
const WIDE := 0.45         # 0.9 m free
const WAY_IN: Array[Vector2] = [Vector2(84.5, 89.2), Vector2(84.5, 86.45), Vector2(87.65, 86.45), Vector2(87.65, 84.2), Vector2(88.3, 82.5), Vector2(89.4, 82.5)]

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

func _lane(a: Vector2, b: Vector2, y: float, height: float, what: String, radius := RADIUS) -> void:
	for i in 21:
		var p := a.lerp(b, i / 20.0)
		_check(_room(Vector3(p.x, y, p.y), height, radius), "%s blocked at %s" % [what, p])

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
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_builder = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var d := GameData.load_data("depot6/heat_node")
	_test_ways()
	_test_floors()
	_test_outside(d)
	_test_windows()
	_test_budget()
	await _test_nav()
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
	for i in range(1, WAY_IN.size()):
		_lane(WAY_IN[i - 1], WAY_IN[i], 0.09, STAND, "the way in", WIDE)
	for i in 24:
		var a := TAU * i / 24.0
		var p := Vector3(86.3 + cos(a) * 0.72, 0.09, 82.4 + sin(a) * 0.72)
		_check(_room(p, STAND, WIDE), "the way round the fire is blocked at %s" % p)
	_lane(Vector2(88.35, 82.4), Vector2(88.35, 80.6), 0.09, STAND, "the way to the cart", WIDE)
	_lane(Vector2(89.0, 82.5), Vector2(89.0, 86.15), 0.09, STAND, "the way along the west front")
	_lane(Vector2(89.0, 86.15), Vector2(97.9, 86.15), 0.05, STAND, "the gap along the north wall")
	_lane(Vector2(89.0, 82.5), Vector2(91.4, 82.5), 0.11, STAND, "the west door")  # over the step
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

	for q: Array in [[90.1, 2.4, 82.5, "canopy"], [90.1, 0.5, 85.2, "barrel"], [91.2, 1.0, 85.6, "north pipe"], [84.95, 0.3, 82.2, "west bench"], [86.2, 0.3, 80.9, "south bench"]]:
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = Vector3(q[0], q[1], q[2])
		_check(not _space.intersect_point(pq, 1).is_empty(), "the %s is not solid" % q[3])
	_check(_ground(90.1, 82.5, 2.3) < 0.2, "the canopy hangs lower than 2.3 m")
	for y in [0.2, 0.3]:
		var fp := PhysicsPointQueryParameters3D.new()
		fp.position = Vector3(86.3, y, 82.4)
		_check(_space.intersect_point(fp, 1).is_empty(), "the fire place cannot be stepped over")
	var trunks := (Depot6HeatNode.grow(d["growth"], _builder.cfg["graveyardGrowth"]["bushes"])["trunks"] as Array)
	_check(trunks.size() > 20, "only %d trees in the thicket" % trunks.size())
	for t: Array in trunks:
		_check(not (t[1] > 88.35 or t[0] < 80.0 or Rect2(90.3, 79.8, 7.4, 6.7).has_point(Vector2(t[0], t[1])) or Vector2(t[0], t[1]).distance_to(Vector2(86.3, 82.4)) < 2.25), "a tree stands in the open at %s" % [t])

# The two glass-block windows (shells.json blockWindows): whole blocks, three knocked out, some cracked.
func _test_windows() -> void:
	var seen := {}
	for r: Dictionary in Depot6Facade.records:
		if r["id"] == "wezel":
			for w: Dictionary in r["windows"]:
				if w["kind"] == "luksfer":
					seen[r["side"]] = w
	_check(seen.size() == 2 and seen.has("N") and seen.has("W"), "glass blocks in the walls %s, not in N and W" % [seen.keys()])
	for side: String in seen:
		var w: Dictionary = seen[side]
		_check((w["gone"] as Array).size() == 3 and not (w["cracked"] as Array).is_empty(), "%s window: %s gone, %s cracked" % [side, w["gone"], w["cracked"]])
	if seen.has("N"):
		var w: Dictionary = seen["N"]
		_check(is_equal_approx(w["a0"], 92.4) and is_equal_approx(w["a1"], 95.4) and is_equal_approx(w["y0"], 1.3) and is_equal_approx(w["y1"], 2.3), "the north window is %s" % w)
		_check((w["gone"] as Array).has(Vector2i(13, 3)), "the rag is stuffed into block (13, 3), but the holes are %s" % [w["gone"]])

func _test_nav() -> void:
	var nav: Depot6Nav = _builder.nav
	var t0 := Time.get_ticks_msec()
	while not nav.ready_ok and Time.get_ticks_msec() - t0 < 60000:
		await physics_frame
	_check(nav.ready_ok, "the nav mesh was not ready")
	for to: Vector3 in [Vector3(89.0, 0.09, 82.5), Vector3(92.0, 0.1, 82.5), Vector3(97.6, -2.5, 82.6)]:
		var p := nav.path(Vector3(31.5, 0, 33), to)
		_check(p.size() > 1 and p[p.size() - 1].distance_to(to) < 0.8, "the way from the gate to %s ends at %s" % [to, p[p.size() - 1] if p.size() > 0 else "nothing"])
	# no other way in is shorter from the footpath: straight through the gap
	var way := nav.path(Vector3(WAY_IN[0].x, 0, WAY_IN[0].y), Vector3(89.0, 0.09, 82.5))
	var long := 0.0
	for i in range(1, way.size()):
		long += way[i - 1].distance_to(way[i])
	_check(way.size() > 1 and way[way.size() - 1].distance_to(Vector3(89.0, 0.09, 82.5)) < 0.8 and long < 12.0, "from the gap to the door guards walk %.1f m" % long)
	var out := nav.path(Vector3(31.5, 0, 33), Vector3(WAY_IN[0].x, 0, WAY_IN[0].y))
	_check(out.size() > 1 and out[out.size() - 1].distance_to(Vector3(WAY_IN[0].x, 0, WAY_IN[0].y)) < 0.8, "no way from the gate to the gap in the thicket")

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
	print("heat node: %d triangles, thicket %d" % [tris, bushes])

func _test_walk() -> void:
	_player.global_position = Vector3(84.5, 0.1, 89.2)
	_player.velocity = Vector3.ZERO
	await _ticks(5)
	var at_door := await _walk(Array(WAY_IN).slice(1))
	_check(Vector2(at_door.x, at_door.z).distance_to(Vector2(89.4, 82.5)) < 0.4, "the walk in from the footpath ended at %s" % at_door)
	var down := await _walk([Vector2(91.3, 82.5), Vector2(91.35, 84.4), Vector2(96.4, 84.4), Vector2(97.6, 82.6)])
	_check(absf(down.y + 2.5) < 0.1 and Vector2(down.x, down.z).distance_to(Vector2(97.6, 82.6)) < 0.4, "the walk down ended at %s" % down)
	var up := await _walk([Vector2(96.4, 84.4), Vector2(91.35, 84.4), Vector2(91.3, 82.5), Vector2(89.4, 82.5)])
	_check(absf(up.y) < 0.15 and up.x < 89.7, "the walk back up ended at %s" % up)
