# The wild allotments between the tin garages and the wagon graveyard of depot 6 (#1147).
#   godot --headless --fixed-fps 60 --path godot -s res://test/depot6_wild_plots_test.gd   -> DEPOT6 WILD PLOTS OK
# The paths are clear of growth and of anything solid; the growth thins out toward the garages; nothing solid stands near the guard's
# route; the two things that are solid have exactly the agreed sizes and hide you from it; the player walks garages -> path -> wagons.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PATH_FREE := 0.5
const ROUTE_Z := 95.5      # guards.json, the graveyard: from x 44 to 88
const ROUTE_FREE := 1.2
const SHED := [46.2, 48.8, 80.6, 82.6, 2.05]   # x0, x1, z0, z1, height: open at z0
const HEAP := [67.0, 69.6, 85.0, 86.1, 1.25]
const YARD := Rect2(84, 79, 15, 8)             # the heat node
const WALK: Array[Vector2] = [Vector2(59.5, 82), Vector2(60.5, 86), Vector2(63, 90.1), Vector2(64.5, 93), Vector2(66, 95.2)]
const MAIN: Array[Vector2] = [Vector2(77, 87.6), Vector2(70, 88.4), Vector2(63, 90.1), Vector2(56, 88.9), Vector2(48, 86.9), Vector2(41, 88.6), Vector2(35, 90.1)]

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_builder = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_builder)
	for i in 3:
		await physics_frame
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var areas := GameData.load_data("depot6/areas")
	var b: Dictionary = GameData.load_data("depot6/ground")["blend"]
	var d := GameData.load_data("depot6/wild_plots")
	var curves := Depot6GroundBlend.curves(areas, b)
	_check(curves.size() == 3, "%d winding paths instead of 3" % curves.size())
	_test_growth(areas, curves)
	_test_ground(curves, b)
	_test_solids(d)
	_test_pieces(d, curves)
	await _test_walk()
	for f in _fails:
		print("DEPOT6 WILD PLOTS FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 WILD PLOTS OK")
	quit(0 if _fails.is_empty() else 1)

func _test_growth(areas: Dictionary, curves: Array) -> void:
	var cfg := GameData.load_data("depot6/shells")
	var g: Dictionary = cfg["graveyardGrowth"]
	var gy: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]
	var rc := Rect2(38, 92, 62, 38)
	var old := Depot6GraveyardGrowth.generate(rc, gy, g)
	var now := Depot6GraveyardGrowth.generate(rc, gy, g, Depot6WildPlots.blocked(areas))
	var no := Depot6WildPlots.blocked(areas)
	var keep := func(p: Array) -> bool: return p[1] >= 99.0
	for k: String in ["tuft_list", "bush_list", "weed_list"]:  # the graveyard north of z 99 is only thinned: on the paths and where something new stands (#1154)
		var was := (old[k] as Array).filter(keep)
		var is_now := (now[k] as Array).filter(keep)
		var half := func(p: Array) -> float: return p[2] * 0.5 if k == "bush_list" else 0.3
		_check(is_now == was.filter(func(p: Array) -> bool: return not no.call(p[0], p[1], half.call(p))), "the graveyard north of z 99 changed: %s" % k)
		_check(is_now.size() > was.size() * 0.8, "%s: only %d of %d left" % [k, is_now.size(), was.size()])
	var wild := Depot6WildPlots.grow({}, areas, gy, g)
	_check(wild == Depot6WildPlots.grow({}, areas, gy, g), "the growth is not the same every time")
	var all := wild.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	for k: String in ["tuft_list", "bush_list", "weed_list"]:
		all.append_array((now[k] as Array).filter(func(p: Array) -> bool: return p[1] < 99.0).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))
	var nearest := INF
	for q: Vector2 in all:
		nearest = minf(nearest, Depot6GroundBlend.off_paths(curves, q))
		_check(not YARD.has_point(q), "something grows in the heat node's yard at %s" % q)
		for r: Array in [SHED, HEAP]:
			_check(not Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2]).has_point(q), "something grows inside the shed or the heap at %s" % q)
	_check(nearest >= PATH_FREE - 0.001, "growth stands %.2f m from a path" % nearest)
	var per := func(z0: float, z1: float) -> float: return all.filter(func(q: Vector2) -> bool: return q.x > 38.0 and q.x < 80.0 and q.y >= z0 and q.y < z1).size() / (42.0 * (z1 - z0))
	var thin: Array = [per.call(77.6, 81.0), per.call(81.0, 85.0), per.call(85.0, 89.0), per.call(89.0, 92.0), per.call(92.0, 96.0)]
	print("plants per m2 from the garages to the wagons: %s, %d of them new, nearest to a path %.2f m" % [thin.map(func(v: float) -> String: return "%.2f" % v), wild.size(), nearest])
	_check(thin[0] < 0.2 and thin[0] < thin[1] and thin[1] < thin[3] and thin[2] < thin[3] * 1.15 and thin[3] > thin[4] * 0.5, "the growth does not thin out evenly: %s" % [thin])

func _test_ground(curves: Array, b: Dictionary) -> void:
	for c: Array in curves:
		for i in range(0, c.size(), 4):
			var q: Vector2 = c[i][0]
			_check(Depot6GroundMap.sample("dirt", q.x, q.y) > 0.5, "the path is lost at %s" % q)
	# the graveyard comes in by a wandering edge: along the old border z 92 it is wild here and open there, and the edge moves by metres
	var n := Depot6GroundBlend.noise(b)
	var edge := []
	for x in range(42, 98, 2):
		for k in 200:
			if Depot6GroundBlend.wild(b, n, Vector2(x, 80.0 + k * 0.1)) > 0.5:
				edge.append(80.0 + k * 0.1)
				break
	_check(edge.size() > 20 and float(edge.max()) - float(edge.min()) > 3.0, "the edge of the thicket is a line: %s" % [edge])
	print("the thicket begins between z %.1f and z %.1f" % [edge.min(), edge.max()])
	for z: float in [98.0, 108.0, 122.0]:
		_check(Depot6GroundMap.sample("ballast", 66, z) > 0.9 and Depot6GroundMap.sample("ballast", 66, z + 5.2) < 0.05, "ballast of the track at z %d" % z)
	var step := 0.0  # no line where the graveyard meets the water works
	for x in range(40, 98):
		for z in [130.5, 133.5]:
			step = maxf(step, absf(Depot6GroundMap.sample("thicket", x, z - 0.2) - Depot6GroundMap.sample("thicket", x, z + 0.2)))
	_check(step < 0.35, "the thicket begins along a line: a step of %.2f" % step)
	print("largest step of the thicket at the water works %.2f" % step)
	_check(Depot6GroundMap.sample("ballast", 60, 96.4) > 0.9 and Depot6GroundMap.sample("ballast", 60, 91.5) < 0.05, "ballast beside the first track, none 6 m off")
	_check(Depot6GroundMap.material().get_shader_parameter("blend_rect") == Vector4(34, 77, 100, 133.5), "the rect: %s" % Depot6GroundMap.material().get_shader_parameter("blend_rect"))

func _solid(x: float, y: float, z: float) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = Vector3(x, y, z)
	return not _space.intersect_point(q, 1).is_empty()

func _sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q).is_empty()

func _test_solids(d: Dictionary) -> void:
	_check((d["solids"] as Array).size() == 4, "%d solid boxes instead of 4" % (d["solids"] as Array).size())
	for s: Array in d["solids"]:
		_check(s[5] < ROUTE_Z - ROUTE_FREE, "a solid within %.1f m of the guard's route: %s" % [ROUTE_FREE, s])
	var e := 0.02
	for r: Array in [SHED, HEAP]:  # inside the faces solid, outside them not
		var mx: float = (r[0] + r[1]) * 0.5
		var mz: float = (r[2] + r[3]) * 0.5
		_check(_solid(r[0] + e, 0.6, mz) and not _solid(r[0] - e, 0.6, mz) and _solid(r[1] - e, 0.6, mz) and not _solid(r[1] + e, 0.6, mz), "west or east face off: %s" % [r])
		_check(_solid(mx, 0.6, r[3] - e) and not _solid(mx, 0.6, r[3] + e), "north face off: %s" % [r])
		_check(_solid(mx, r[4] - e, r[3] - e) and not _solid(mx, r[4] + e, r[3] - e), "height off: %s" % [r])
	_check(_solid(68.3, 0.6, 85.0 + e) and not _solid(68.3, 0.6, 85.0 - e), "the south face of the heap")
	_check(not _solid(47.5, 0.6, 80.7) and not _solid(47.5, 1.9, 81.5) and not _solid(46.32, 0.6, 81.6) and not _solid(47.5, 0.6, 82.48), "the shed should be open to the south, 0.1 m walls, no roof")
	for x in range(44, 89, 2):  # hidden from everywhere on the route: standing in the shed, crouching behind the heap
		_check(not _sees(Vector3(x, 1.6, ROUTE_Z), Vector3(47.5, 1.7, 81.7)), "the guard at x %d sees who stands in the shed" % x)
	for x in range(60, 77, 2):
		_check(not _sees(Vector3(x, 1.6, ROUTE_Z), Vector3(68.3, 1.05, 84.55)), "the guard at x %d sees who crouches behind the heap" % x)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.82
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [_player.get_rid()]
	for x in range(35, 100):  # wade anywhere along the strip: only the shed and the heap stop you between the paths and the garages
		for z: float in [78.2, 79.5, 83.6, 87.4, 88.4, 90.0]:
			if x >= 80 and z < 89.0:  # the trees round the heat node
				continue
			q.transform.origin = Vector3(x, 1.2 + Depot6Relief.at(x, z), z)  # over the banks too, but round their trees (depot6_relief_test.gd)
			if (_builder.tree_info["more"] as Array).any(func(t: Array) -> bool: return Vector2(t[0], t[1]).distance_to(Vector2(x, z)) < 0.8):
				continue
			_check(_space.intersect_shape(q, 1).is_empty(), "something solid at %d, %.1f" % [x, z])

func _test_pieces(d: Dictionary, curves: Array) -> void:
	var shapes := {}
	for s: Dictionary in (_builder.zones["old"] as Depot6Zone).shapes:
		if s["set"] == "wild":
			shapes[s["id"]] = s
	_check(shapes.size() == (d["pieces"] as Array).size() + (d["beds"] as Array).size(), "%d things stand there, not %d" % [shapes.size(), (d["pieces"] as Array).size() + (d["beds"] as Array).size()])
	var tris := 0
	for id: String in shapes:
		var s: Dictionary = shapes[id]
		tris += (s["layer"]["idx"] as PackedInt32Array).size() / 3
		var turn := Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
		for v: Vector3 in s["layer"]["pos"]:
			var p := turn * v
			_check(p.y > -0.4 and p.y < 2.6, "%s reaches y %.2f" % [id, p.y])
			if Depot6GroundBlend.off_paths(curves, Vector2(p.x, p.z)) < 0.0 and p.y > 0.12:
				_check(false, "%s lies on a path at %.1f, %.1f" % [id, p.x, p.z])
				break
	print("%d things, %d triangles" % [shapes.size(), tris])
	_check(tris < 8000, "%d triangles" % tris)
	var beds: Array = d["beds"]
	for bed: Array in beds:
		_check(Depot6GroundMap.sample("mud", bed[0], bed[1]) > 0.5, "no black earth in the bed at %.1f, %.1f" % [bed[0], bed[1]])
		_check(absf(float(bed[4])) >= 3.0, "the bed at %.1f, %.1f lies straight" % [bed[0], bed[1]])

func _walk(from: Vector2, points: Array[Vector2], what: String) -> void:
	_player.global_position = Vector3(from.x, 0.1, from.y)
	_player.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	for to: Vector2 in points:
		var ok := false
		for i in 600:
			var d := to - Vector2(_player.global_position.x, _player.global_position.z)
			if d.length() < 0.2:
				ok = true
				break
			_player.rotation.y = atan2(-d.x, -d.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
		if not ok:
			_check(false, "%s: stuck at %s on the way to %s" % [what, _player.global_position, to])
			return

func _test_walk() -> void:
	await _walk(Vector2(59.5, 77.6), WALK, "garage gap to the wagons")
	await _walk(Vector2(84.5, 88.4), MAIN, "heat node to the road")
	await _walk(Vector2(47.5, 78.6), [Vector2(47.5, 81.7)], "into the shed")
